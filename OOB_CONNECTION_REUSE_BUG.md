# OOB connection reuse ignores invitation intent and never verifies liveness

## Status

Confirmed bug in ACA-Py itself (`acapy_agent/protocols/out_of_band/v1_0/manager.py`).
Not a wallet-side (e.g. BC Wallet) issue — the receiving agent's own OOB
handling binds to the wrong connection before the peer is ever involved.

## Where

`OutOfBandManager.receive_invitation()` in
`acapy_agent/protocols/out_of_band/v1_0/manager.py`.

## Root cause

When an inbound OOB invitation's service is a public DID or `did:peer`,
`receive_invitation()` looks up a prior completed connection for that DID
and attaches it to the new exchange *before* it checks what the current
invitation is actually asking for, and *without* ever asking the peer
whether that old connection is still valid:

```python
conn_rec = None

# Find existing connection - only if started by an invitation with Public DID
# (or did:peer) and use_existing_connection is true
if (
    public_did is not None and use_existing_connection
):  # invite has public DID: seek existing connection
    conn_rec = await ConnRecord.find_existing_connection(
        session=session, their_public_did=search_public_did
    )

oob_record = OobRecord(
    ...
    connection_id=conn_rec.connection_id if conn_rec else None,  # stamped in early
)

# Try to reuse the connection. If not accepted sets the conn_rec to None
if conn_rec and not invitation.requests_attach:  # skipped whenever an attachment is present
    oob_record = await self._handle_handshake_reuse(oob_record, conn_rec, invitation._version)
    if oob_record.state != OobRecord.STATE_ACCEPTED:
        conn_rec = None  # only reachable when there's no attachment

if not conn_rec and invitation.handshake_protocols:
    oob_record = await self._perform_handshake(...)  # never reached if conn_rec survived above
```

Two properties of this code cause the bug:

- `use_existing_connection` defaults to `true` at the API layer
  (`acapy_agent/protocols/out_of_band/v1_0/routes.py:471`), so the lookup
  runs by default for any invitation whose service is a public/peer DID.
- `ConnRecord.find_existing_connection()`
  (`acapy_agent/connections/models/conn_record.py:376-395`) is a pure local
  tag query for `their_public_did` in `COMPLETED` state — it does not
  contact the peer and knows nothing about the current invitation's
  `handshake_protocols` / `requests_attach`.
- The only mechanism that does contact the peer to confirm the connection
  is still usable — the RFC 0434 `HandshakeReuse` / `HandshakeReuseAccept`
  round trip — is gated by `not invitation.requests_attach`, so it never
  runs for any invitation that also carries an attached message (a
  credential offer, a proof request, etc).

The code conflates two separate questions: *"should I ask the peer to reuse
this connection"* and *"should I trust the local record and bind to it."*
Those only coincide for handshake-only invitations with no attachment.
Whenever an attachment is present, the code skips straight to trusting an
unverified local record and never re-checks the current invitation's own
stated intent.

## Symptom 1 — a connectionless invitation inherits a connection it never asked for

1. Peer A and Peer B first exchange an OOB invitation with
   `handshake_protocols` set (`connectionless = false`). A `ConnRecord` is
   created and reaches `COMPLETED`.
2. Later, Peer A sends a new, unrelated invitation meant to be
   connectionless — `requests_attach` only, no `handshake_protocols`.
3. The service is still Peer A's DID, so `find_existing_connection()`
   matches the old record and stamps it onto `oob_record.connection_id`
   before intent is checked.
4. The reuse-message check is `false` (an attachment is present), so it's
   skipped — but `conn_rec` is never cleared.
5. The block that would create a fresh connectionless signing key never
   runs. The attachment is processed against the old connection instead,
   and a `connection_id` / contact keeps coming back regardless of what the
   new invitation asked for.

The mirror case — a peer whose first engagement was connectionless staying
connectionless forever after — is not a separate bug: no `ConnRecord` was
ever created for a purely connectionless exchange, so there is nothing for
later lookups to find.

## Symptom 2 — a deleted peer connection is never detected when an offer is attached

1. Peer A and Peer B connect; the handshake completes and Peer A's
   `ConnRecord` reaches `COMPLETED`.
2. Peer B deletes their side of the connection.
3. Peer A issues a new invitation with both `handshake_protocols`
   (`connectionless = false`) and `requests_attach` (e.g. a credential
   offer riding along with a connection request).
4. `find_existing_connection()` still returns Peer A's old `COMPLETED`
   record — Peer A's own side has no idea Peer B deleted theirs.
5. Because an attachment is present, the `HandshakeReuse` round trip — the
   one check that would time out and reveal the peer no longer recognizes
   the connection — is skipped entirely.
6. `conn_rec` survives, so `_perform_handshake()` (which would open a fresh
   connection) never runs either.
7. The exchange binds to a dead connection. Nothing is sent that Peer B's
   side has any record to respond to. The exchange stalls silently on both
   ends.

This is the same invitation shape (handshake protocol + attached offer)
fixed for self-issuance in commits `d062ce1e4` / `2f11f98b8` — the liveness
gap lives in the same area of code.

## Suggested fix

1. Don't stamp `conn_rec.connection_id` onto `oob_record` before the
   current invitation's intent is evaluated — gate the initial lookup on
   the invitation actually wanting a connection, not merely on the service
   being a DID seen before.
2. Drop the `not invitation.requests_attach` condition from the reuse gate.
   Run `HandshakeReuse` / `HandshakeReuseAccept` whenever a candidate
   `conn_rec` exists and the invitation isn't purely connectionless —
   attachment or not.
3. Only process the attached message once a connection has been confirmed
   live (reuse-accepted) or freshly created. On a reuse timeout, fall
   through to `_perform_handshake()` before touching the attachment — this
   is what makes the "peer deleted their side" case self-heal.

## Test coverage gap

`acapy_agent/protocols/out_of_band/v1_0/tests/test_manager.py`:

- `test_request_attach_oob_message_processor_connectionless` covers an
  attachment with no public-DID service, so the lookup never fires.
- `test_request_attach_oob_message_processor_connection` covers attachment
  + handshake + an existing connection, but only the *intentional*-reuse
  path.

Missing: an attachment-bearing invitation where
`find_existing_connection()` returns a record the peer no longer
recognizes — the exact case both symptoms above hide in.
