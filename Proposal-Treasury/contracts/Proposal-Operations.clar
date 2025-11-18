;; Decentralized Treasury Management System
;; A governance-controlled treasury contract for managing DAO funds including STX and SIP-010 tokens with proposal-based approval workflows and grant distribution mechanisms

;; Error constants
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-INSUFFICIENT-FUNDS (err u101))
(define-constant ERR-INVALID-AMOUNT (err u102))
(define-constant ERR-TRANSFER-FAILED (err u103))
(define-constant ERR-UNSUPPORTED-TOKEN (err u104))
(define-constant ERR-PROPOSAL-NOT-APPROVED (err u105))
(define-constant ERR-INVALID-ADDRESS (err u106))
(define-constant ERR-INVALID-PROPOSAL-ID (err u107))

;; SIP-010 fungible token trait definition
(define-trait sip-010-trait
  (
    (transfer (uint principal principal (optional (buff 34))) (response bool uint))
    (get-name () (response (string-ascii 32) uint))
    (get-symbol () (response (string-ascii 32) uint))
    (get-decimals () (response uint uint))
    (get-balance (principal) (response uint uint))
    (get-total-supply () (response uint uint))
    (get-token-uri () (response (optional (string-utf8 256)) uint))
  )
)

;; Data variables
(define-data-var dao-governance-address principal tx-sender)
(define-data-var event-counter uint u0)

;; Data maps
(define-map token-whitelist principal bool)
(define-map treasury-token-holdings principal uint)
(define-map pending-proposal-approvals uint bool)
(define-map pending-grant-approvals { recipient: principal, amount: uint, token: (optional principal) } bool)

;; Private helper functions
(define-private (validate-authorization (caller principal))
  (or 
    (is-eq caller (var-get dao-governance-address))
    (is-eq caller (as-contract tx-sender))
  )
)

(define-private (is-valid-principal (address principal))
  (is-standard address)
)

(define-private (is-valid-proposal-id (proposal-id uint))
  (and (> proposal-id u0) (<= proposal-id u1000000))
)

(define-private (validate-optional-token (token-opt (optional principal)))
  (match token-opt
    token-principal (and (is-valid-principal token-principal) (default-to false (map-get? token-whitelist token-principal)))
    true
  )
)

;; Read-only functions
(define-read-only (get-treasury-stx-balance)
  (stx-get-balance (as-contract tx-sender))
)

(define-read-only (get-treasury-token-balance (token-address principal))
  (default-to u0 (map-get? treasury-token-holdings token-address))
)

(define-read-only (check-token-whitelist-status (token-address principal))
  (default-to false (map-get? token-whitelist token-address))
)

(define-read-only (check-proposal-approval-status (proposal-identifier uint))
  (default-to false (map-get? pending-proposal-approvals proposal-identifier))
)

(define-read-only (check-grant-approval-status (recipient principal) (amount uint) (token (optional principal)))
  (default-to false (map-get? pending-grant-approvals { recipient: recipient, amount: amount, token: token }))
)

(define-read-only (get-governance-address)
  (var-get dao-governance-address)
)

(define-read-only (get-current-event-counter)
  (var-get event-counter)
)

;; Governance management functions
(define-public (update-governance-address (new-governance-address principal))
  (begin
    (asserts! (validate-authorization tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-principal new-governance-address) ERR-INVALID-ADDRESS)
    (var-set dao-governance-address new-governance-address)
    (ok true)
  )
)

(define-public (whitelist-token (token-address principal))
  (begin
    (asserts! (validate-authorization tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-principal token-address) ERR-INVALID-ADDRESS)
    (map-set token-whitelist token-address true)
    (ok true)
  )
)

(define-public (remove-token-from-whitelist (token-address principal))
  (begin
    (asserts! (validate-authorization tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-principal token-address) ERR-INVALID-ADDRESS)
    (map-delete token-whitelist token-address)
    (ok true)
  )
)

;; STX treasury operations
(define-public (deposit-stx (deposit-amount uint))
  (begin
    (asserts! (> deposit-amount u0) ERR-INVALID-AMOUNT)
    (try! (stx-transfer? deposit-amount tx-sender (as-contract tx-sender)))
    (var-set event-counter (+ (var-get event-counter) u1))
    (print {
      event: "stx-received",
      event-id: (var-get event-counter),
      amount: deposit-amount,
      sender: tx-sender
    })
    (ok deposit-amount)
  )
)

(define-public (authorize-proposal (proposal-identifier uint))
  (begin
    (asserts! (validate-authorization tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-proposal-id proposal-identifier) ERR-INVALID-PROPOSAL-ID)
    (map-set pending-proposal-approvals proposal-identifier true)
    (ok true)
  )
)

(define-public (execute-stx-transfer (proposal-identifier uint) (destination-address principal) (transfer-amount uint))
  (begin
    (asserts! (validate-authorization tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> transfer-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (is-valid-principal destination-address) ERR-INVALID-ADDRESS)
    (asserts! (default-to false (map-get? pending-proposal-approvals proposal-identifier)) ERR-PROPOSAL-NOT-APPROVED)
    (asserts! (>= (stx-get-balance (as-contract tx-sender)) transfer-amount) ERR-INSUFFICIENT-FUNDS)
    (try! (as-contract (stx-transfer? transfer-amount tx-sender destination-address)))
    (map-delete pending-proposal-approvals proposal-identifier)
    (var-set event-counter (+ (var-get event-counter) u1))
    (print {
      event: "stx-transferred",
      event-id: (var-get event-counter),
      proposal-id: proposal-identifier,
      recipient: destination-address,
      amount: transfer-amount
    })
    (ok transfer-amount)
  )
)

;; Grant management functions
(define-public (authorize-contributor-grant (grant-recipient principal) (grant-amount uint) (grant-token (optional principal)))
  (let (
    (validated-token (if (is-some grant-token) grant-token grant-token))
  )
    (asserts! (validate-authorization tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> grant-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (is-valid-principal grant-recipient) ERR-INVALID-ADDRESS)
    (asserts! (validate-optional-token grant-token) ERR-UNSUPPORTED-TOKEN)
    (map-set pending-grant-approvals 
      { recipient: grant-recipient, amount: grant-amount, token: validated-token }
      true
    )
    (var-set event-counter (+ (var-get event-counter) u1))
    (print {
      event: "grant-approved",
      event-id: (var-get event-counter),
      recipient: grant-recipient,
      amount: grant-amount,
      token: validated-token
    })
    (ok true)
  )
)

(define-public (claim-stx-grant (grant-recipient principal) (grant-amount uint))
  (let (
    (grant-authorization-key { recipient: grant-recipient, amount: grant-amount, token: none })
  )
    (asserts! (is-valid-principal grant-recipient) ERR-INVALID-ADDRESS)
    (asserts! (default-to false (map-get? pending-grant-approvals grant-authorization-key)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (>= (stx-get-balance (as-contract tx-sender)) grant-amount) ERR-INSUFFICIENT-FUNDS)
    (try! (as-contract (stx-transfer? grant-amount tx-sender grant-recipient)))
    (map-delete pending-grant-approvals grant-authorization-key)
    (var-set event-counter (+ (var-get event-counter) u1))
    (print {
      event: "stx-grant-executed",
      event-id: (var-get event-counter),
      recipient: grant-recipient,
      amount: grant-amount
    })
    (ok grant-amount)
  )
)

;; Token treasury operations
(define-public (deposit-fungible-token (deposit-amount uint) (token-contract <sip-010-trait>))
  (let (
    (token-address (contract-of token-contract))
    (current-holdings (default-to u0 (map-get? treasury-token-holdings token-address)))
  )
    (asserts! (> deposit-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (default-to false (map-get? token-whitelist token-address)) ERR-UNSUPPORTED-TOKEN)
    (try! (contract-call? token-contract transfer deposit-amount tx-sender (as-contract tx-sender) none))
    (map-set treasury-token-holdings token-address (+ current-holdings deposit-amount))
    (var-set event-counter (+ (var-get event-counter) u1))
    (print {
      event: "token-deposited",
      event-id: (var-get event-counter),
      amount: deposit-amount,
      token: token-address,
      depositor: tx-sender
    })
    (ok deposit-amount)
  )
)

(define-public (claim-token-grant (grant-recipient principal) (grant-amount uint) (token-contract <sip-010-trait>))
  (let (
    (token-address (contract-of token-contract))
    (grant-authorization-key { recipient: grant-recipient, amount: grant-amount, token: (some token-address) })
    (current-holdings (default-to u0 (map-get? treasury-token-holdings token-address)))
  )
    (asserts! (default-to false (map-get? pending-grant-approvals grant-authorization-key)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (default-to false (map-get? token-whitelist token-address)) ERR-UNSUPPORTED-TOKEN)
    (asserts! (>= current-holdings grant-amount) ERR-INSUFFICIENT-FUNDS)
    (try! (as-contract (contract-call? token-contract transfer grant-amount tx-sender grant-recipient none)))
    (map-set treasury-token-holdings token-address (- current-holdings grant-amount))
    (map-delete pending-grant-approvals grant-authorization-key)
    (var-set event-counter (+ (var-get event-counter) u1))
    (print {
      event: "token-grant-executed",
      event-id: (var-get event-counter),
      recipient: grant-recipient,
      amount: grant-amount,
      token: token-address
    })
    (ok grant-amount)
  )
)

;; Emergency recovery function
(define-public (execute-emergency-stx-withdrawal (withdrawal-amount uint) (recovery-address principal))
  (begin
    (asserts! (is-eq tx-sender (var-get dao-governance-address)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> withdrawal-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (is-valid-principal recovery-address) ERR-INVALID-ADDRESS)
    (asserts! (>= (stx-get-balance (as-contract tx-sender)) withdrawal-amount) ERR-INSUFFICIENT-FUNDS)
    (try! (as-contract (stx-transfer? withdrawal-amount tx-sender recovery-address)))
    (var-set event-counter (+ (var-get event-counter) u1))
    (print {
      event: "emergency-withdrawal",
      event-id: (var-get event-counter),
      amount: withdrawal-amount,
      recipient: recovery-address
    })
    (ok withdrawal-amount)
  )
)