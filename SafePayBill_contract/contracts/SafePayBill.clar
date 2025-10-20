;; title: SafePayBill
;; version: 1.0.0
;; summary: A trust-based invoicing system with buyer/seller protection and automated dispute resolution
;; description: SafePayBill enables secure transactions between buyers and sellers with escrow functionality,
;;              dispute resolution mechanisms, and automated fund release based on invoice status.

;; traits
;;

;; token definitions
;;

;; constants
;;

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVOICE-NOT-FOUND (err u101))
(define-constant ERR-INVOICE-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-INVALID-STATUS (err u104))
(define-constant ERR-PAYMENT-FAILED (err u105))
(define-constant ERR-ALREADY-PAID (err u106))
(define-constant ERR-NOT-DISPUTED (err u107))
(define-constant ERR-ALREADY-DISPUTED (err u108))
(define-constant ERR-DISPUTE-TIMEOUT (err u109))
(define-constant ERR-INSUFFICIENT-FUNDS (err u110))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Fee percentage (1% = 100 basis points, max 10000 = 100%)
(define-constant PLATFORM-FEE u100) ;; 1%

;; Dispute resolution timeframe (in blocks, ~144 blocks per day)
(define-constant DISPUTE-WINDOW u1008) ;; ~7 days

;; Invoice status codes
(define-constant STATUS-PENDING u0)
(define-constant STATUS-PAID u1)
(define-constant STATUS-COMPLETED u2)
(define-constant STATUS-DISPUTED u3)
(define-constant STATUS-RESOLVED-SELLER u4)
(define-constant STATUS-RESOLVED-BUYER u5)
(define-constant STATUS-CANCELLED u6)

;; data vars
;;

;; Counter for invoice IDs
(define-data-var invoice-counter uint u0)

;; Platform fee collected
(define-data-var platform-fees uint u0)

;; data maps
;;

;; Invoice structure
(define-map invoices
  uint ;; invoice-id
  {
    seller: principal,
    buyer: principal,
    amount: uint,
    description: (string-ascii 256),
    status: uint,
    created-at: uint,
    paid-at: (optional uint),
    completed-at: (optional uint),
    disputed-at: (optional uint),
    dispute-reason: (optional (string-ascii 256))
  }
)

;; Escrow balances for each invoice
(define-map escrow-balances uint uint)

;; Dispute votes (for future enhancement - community voting)
(define-map dispute-votes
  { invoice-id: uint, voter: principal }
  { vote-for-seller: bool, voted-at: uint }
)

;; public functions
;;

;; Create a new invoice
(define-public (create-invoice (buyer principal) (amount uint) (description (string-ascii 256)))
  (let
    (
      (invoice-id (+ (var-get invoice-counter) u1))
    )
    ;; Validate inputs
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (not (is-eq buyer tx-sender)) ERR-NOT-AUTHORIZED)

    ;; Create invoice
    (map-set invoices invoice-id {
      seller: tx-sender,
      buyer: buyer,
      amount: amount,
      description: description,
      status: STATUS-PENDING,
      created-at: stacks-block-height,
      paid-at: none,
      completed-at: none,
      disputed-at: none,
      dispute-reason: none
    })

    ;; Initialize escrow balance
    (map-set escrow-balances invoice-id u0)

    ;; Increment counter
    (var-set invoice-counter invoice-id)

    (ok invoice-id)
  )
)

;; Pay an invoice (buyer pays into escrow)
(define-public (pay-invoice (invoice-id uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices invoice-id) ERR-INVOICE-NOT-FOUND))
      (amount (get amount invoice))
    )
    ;; Verify buyer is paying
    (asserts! (is-eq tx-sender (get buyer invoice)) ERR-NOT-AUTHORIZED)

    ;; Verify invoice is pending
    (asserts! (is-eq (get status invoice) STATUS-PENDING) ERR-INVALID-STATUS)

    ;; Transfer funds to contract (escrow)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

    ;; Update escrow balance
    (map-set escrow-balances invoice-id amount)

    ;; Update invoice status
    (map-set invoices invoice-id (merge invoice {
      status: STATUS-PAID,
      paid-at: (some stacks-block-height)
    }))

    (ok true)
  )
)

;; Complete invoice (buyer confirms delivery/service)
(define-public (complete-invoice (invoice-id uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices invoice-id) ERR-INVOICE-NOT-FOUND))
      (escrow-amount (unwrap! (map-get? escrow-balances invoice-id) ERR-INVOICE-NOT-FOUND))
      (fee-amount (/ (* escrow-amount PLATFORM-FEE) u10000))
      (seller-amount (- escrow-amount fee-amount))
    )
    ;; Verify buyer is completing
    (asserts! (is-eq tx-sender (get buyer invoice)) ERR-NOT-AUTHORIZED)

    ;; Verify invoice is paid
    (asserts! (is-eq (get status invoice) STATUS-PAID) ERR-INVALID-STATUS)

    ;; Transfer funds to seller
    (try! (as-contract (stx-transfer? seller-amount tx-sender (get seller invoice))))

    ;; Update platform fees
    (var-set platform-fees (+ (var-get platform-fees) fee-amount))

    ;; Clear escrow
    (map-set escrow-balances invoice-id u0)

    ;; Update invoice status
    (map-set invoices invoice-id (merge invoice {
      status: STATUS-COMPLETED,
      completed-at: (some stacks-block-height)
    }))

    (ok true)
  )
)

;; Auto-complete invoice after dispute window expires (seller can trigger)
(define-public (auto-complete-invoice (invoice-id uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices invoice-id) ERR-INVOICE-NOT-FOUND))
      (escrow-amount (unwrap! (map-get? escrow-balances invoice-id) ERR-INVOICE-NOT-FOUND))
      (paid-at-block (unwrap! (get paid-at invoice) ERR-INVALID-STATUS))
      (fee-amount (/ (* escrow-amount PLATFORM-FEE) u10000))
      (seller-amount (- escrow-amount fee-amount))
    )
    ;; Verify seller is calling
    (asserts! (is-eq tx-sender (get seller invoice)) ERR-NOT-AUTHORIZED)

    ;; Verify invoice is paid
    (asserts! (is-eq (get status invoice) STATUS-PAID) ERR-INVALID-STATUS)

    ;; Verify dispute window has passed
    (asserts! (>= (- stacks-block-height paid-at-block) DISPUTE-WINDOW) ERR-DISPUTE-TIMEOUT)

    ;; Transfer funds to seller
    (try! (as-contract (stx-transfer? seller-amount tx-sender (get seller invoice))))

    ;; Update platform fees
    (var-set platform-fees (+ (var-get platform-fees) fee-amount))

    ;; Clear escrow
    (map-set escrow-balances invoice-id u0)

    ;; Update invoice status
    (map-set invoices invoice-id (merge invoice {
      status: STATUS-COMPLETED,
      completed-at: (some stacks-block-height)
    }))

    (ok true)
  )
)

;; Dispute an invoice (buyer initiates dispute)
(define-public (dispute-invoice (invoice-id uint) (reason (string-ascii 256)))
  (let
    (
      (invoice (unwrap! (map-get? invoices invoice-id) ERR-INVOICE-NOT-FOUND))
      (paid-at-block (unwrap! (get paid-at invoice) ERR-INVALID-STATUS))
    )
    ;; Verify buyer is disputing
    (asserts! (is-eq tx-sender (get buyer invoice)) ERR-NOT-AUTHORIZED)

    ;; Verify invoice is paid
    (asserts! (is-eq (get status invoice) STATUS-PAID) ERR-INVALID-STATUS)

    ;; Verify within dispute window
    (asserts! (< (- stacks-block-height paid-at-block) DISPUTE-WINDOW) ERR-DISPUTE-TIMEOUT)

    ;; Update invoice status
    (map-set invoices invoice-id (merge invoice {
      status: STATUS-DISPUTED,
      disputed-at: (some stacks-block-height),
      dispute-reason: (some reason)
    }))

    (ok true)
  )
)

;; Resolve dispute in favor of seller (contract owner or arbitrator)
(define-public (resolve-dispute-for-seller (invoice-id uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices invoice-id) ERR-INVOICE-NOT-FOUND))
      (escrow-amount (unwrap! (map-get? escrow-balances invoice-id) ERR-INVOICE-NOT-FOUND))
      (fee-amount (/ (* escrow-amount PLATFORM-FEE) u10000))
      (seller-amount (- escrow-amount fee-amount))
    )
    ;; Verify contract owner is resolving
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

    ;; Verify invoice is disputed
    (asserts! (is-eq (get status invoice) STATUS-DISPUTED) ERR-NOT-DISPUTED)

    ;; Transfer funds to seller
    (try! (as-contract (stx-transfer? seller-amount tx-sender (get seller invoice))))

    ;; Update platform fees
    (var-set platform-fees (+ (var-get platform-fees) fee-amount))

    ;; Clear escrow
    (map-set escrow-balances invoice-id u0)

    ;; Update invoice status
    (map-set invoices invoice-id (merge invoice {
      status: STATUS-RESOLVED-SELLER,
      completed-at: (some stacks-block-height)
    }))

    (ok true)
  )
)

;; Resolve dispute in favor of buyer (contract owner or arbitrator)
(define-public (resolve-dispute-for-buyer (invoice-id uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices invoice-id) ERR-INVOICE-NOT-FOUND))
      (escrow-amount (unwrap! (map-get? escrow-balances invoice-id) ERR-INVOICE-NOT-FOUND))
    )
    ;; Verify contract owner is resolving
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

    ;; Verify invoice is disputed
    (asserts! (is-eq (get status invoice) STATUS-DISPUTED) ERR-NOT-DISPUTED)

    ;; Refund full amount to buyer (no fee taken)
    (try! (as-contract (stx-transfer? escrow-amount tx-sender (get buyer invoice))))

    ;; Clear escrow
    (map-set escrow-balances invoice-id u0)

    ;; Update invoice status
    (map-set invoices invoice-id (merge invoice {
      status: STATUS-RESOLVED-BUYER,
      completed-at: (some stacks-block-height)
    }))

    (ok true)
  )
)

;; Cancel invoice (only if not yet paid)
(define-public (cancel-invoice (invoice-id uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices invoice-id) ERR-INVOICE-NOT-FOUND))
    )
    ;; Verify seller is cancelling
    (asserts! (is-eq tx-sender (get seller invoice)) ERR-NOT-AUTHORIZED)

    ;; Verify invoice is pending
    (asserts! (is-eq (get status invoice) STATUS-PENDING) ERR-INVALID-STATUS)

    ;; Update invoice status
    (map-set invoices invoice-id (merge invoice {
      status: STATUS-CANCELLED,
      completed-at: (some stacks-block-height)
    }))

    (ok true)
  )
)

;; Withdraw platform fees (contract owner only)
(define-public (withdraw-fees (recipient principal))
  (let
    (
      (fees (var-get platform-fees))
    )
    ;; Verify contract owner is withdrawing
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

    ;; Verify there are fees to withdraw
    (asserts! (> fees u0) ERR-INSUFFICIENT-FUNDS)

    ;; Transfer fees
    (try! (as-contract (stx-transfer? fees tx-sender recipient)))

    ;; Reset platform fees
    (var-set platform-fees u0)

    (ok fees)
  )
)

;; read only functions
;;

;; Get invoice details
(define-read-only (get-invoice (invoice-id uint))
  (ok (map-get? invoices invoice-id))
)

;; Get escrow balance for an invoice
(define-read-only (get-escrow-balance (invoice-id uint))
  (ok (map-get? escrow-balances invoice-id))
)

;; Get current invoice counter
(define-read-only (get-invoice-counter)
  (ok (var-get invoice-counter))
)

;; Get platform fees collected
(define-read-only (get-platform-fees)
  (ok (var-get platform-fees))
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (ok CONTRACT-OWNER)
)

;; Check if invoice can be auto-completed
(define-read-only (can-auto-complete (invoice-id uint))
  (match (map-get? invoices invoice-id)
    invoice
      (match (get paid-at invoice)
        paid-at-block
          (ok (and
            (is-eq (get status invoice) STATUS-PAID)
            (>= (- stacks-block-height paid-at-block) DISPUTE-WINDOW)
          ))
        (ok false)
      )
    (ok false)
  )
)

;; Check if invoice can be disputed
(define-read-only (can-dispute (invoice-id uint))
  (match (map-get? invoices invoice-id)
    invoice
      (match (get paid-at invoice)
        paid-at-block
          (ok (and
            (is-eq (get status invoice) STATUS-PAID)
            (< (- stacks-block-height paid-at-block) DISPUTE-WINDOW)
          ))
        (ok false)
      )
    (ok false)
  )
)

;; private functions
;;
