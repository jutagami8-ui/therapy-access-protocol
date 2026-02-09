;; Therapy Access Protocol
;; A privacy-preserving mental health therapy payment system
;; Enables pay-as-you-go therapy with tokenized session credits

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-insufficient-balance (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-already-exists (err u105))
(define-constant err-not-verified (err u106))
(define-constant err-session-invalid (err u107))
(define-constant err-session-used (err u108))
(define-constant err-transfer-failed (err u109))
(define-constant err-paused (err u110))
(define-constant err-invalid-price (err u111))
(define-constant err-session-expired (err u112))

;; Protocol configuration
(define-constant min-credit-purchase u1000000) ;; 1 STX minimum
(define-constant protocol-fee-percent u5) ;; 5% protocol fee
(define-constant max-session-price u100000000) ;; 100 STX max per session
(define-constant min-session-price u1000000) ;; 1 STX min per session
(define-constant session-validity-blocks u144) ;; ~24 hours

;; Data Variables
(define-data-var protocol-paused bool false)
(define-data-var total-credits-issued uint u0)
(define-data-var total-sessions-completed uint u0)
(define-data-var protocol-treasury uint u0)
(define-data-var next-session-id uint u1)
(define-data-var therapist-count uint u0)

;; Data Maps

;; Patient credit balances
(define-map patient-balances
  principal
  {
    credits: uint,
    total-purchased: uint,
    total-spent: uint,
    sessions-attended: uint,
    last-purchase-block: uint
  }
)

;; Therapist profiles
(define-map therapist-profiles
  principal
  {
    verified: bool,
    session-price: uint,
    total-sessions: uint,
    total-earnings: uint,
    pending-earnings: uint,
    registration-block: uint,
    specialization-hash: (buff 32)
  }
)

;; Session records
(define-map session-records
  uint
  {
    patient: principal,
    therapist: principal,
    credits-paid: uint,
    session-hash: (buff 32),
    booked-at-block: uint,
    completed: bool,
    completed-at-block: uint,
    refunded: bool
  }
)

;; Session validation tokens
(define-map session-tokens
  (buff 32)
  {
    session-id: uint,
    valid: bool,
    used: bool
  }
)

;; Patient session history tracking
(define-map patient-session-ids
  { patient: principal, index: uint }
  uint
)

;; Therapist session history tracking
(define-map therapist-session-ids
  { therapist: principal, index: uint }
  uint
)

;; Read-only functions

(define-read-only (get-patient-balance (patient principal))
  (ok (default-to 
    { credits: u0, total-purchased: u0, total-spent: u0, sessions-attended: u0, last-purchase-block: u0 }
    (map-get? patient-balances patient)))
)

(define-read-only (get-therapist-profile (therapist principal))
  (ok (map-get? therapist-profiles therapist))
)

(define-read-only (get-session-details (session-id uint))
  (ok (map-get? session-records session-id))
)

(define-read-only (is-therapist-verified (therapist principal))
  (ok (default-to false
    (get verified (map-get? therapist-profiles therapist))))
)

(define-read-only (get-protocol-stats)
  (ok {
    total-credits-issued: (var-get total-credits-issued),
    total-sessions-completed: (var-get total-sessions-completed),
    protocol-treasury: (var-get protocol-treasury),
    therapist-count: (var-get therapist-count),
    paused: (var-get protocol-paused)
  })
)

(define-read-only (calculate-protocol-fee (amount uint))
  (ok (/ (* amount protocol-fee-percent) u100))
)

(define-read-only (get-session-token-status (token (buff 32)))
  (ok (map-get? session-tokens token))
)

(define-read-only (get-patient-session-at-index (patient principal) (index uint))
  (ok (map-get? patient-session-ids { patient: patient, index: index }))
)

(define-read-only (get-therapist-session-at-index (therapist principal) (index uint))
  (ok (map-get? therapist-session-ids { therapist: therapist, index: index }))
)

;; Public functions

;; Patient Functions

(define-public (purchase-credits (amount uint))
  (let
    (
      (buyer tx-sender)
      (current-balance (default-to 
        { credits: u0, total-purchased: u0, total-spent: u0, sessions-attended: u0, last-purchase-block: u0 }
        (map-get? patient-balances buyer)))
      (fee (/ (* amount protocol-fee-percent) u100))
      (credits-to-add (- amount fee))
    )
    (asserts! (not (var-get protocol-paused)) err-paused)
    (asserts! (>= amount min-credit-purchase) err-invalid-amount)
    
    (try! (stx-transfer? amount buyer (as-contract tx-sender)))
    
    (map-set patient-balances buyer
      (merge current-balance {
        credits: (+ (get credits current-balance) credits-to-add),
        total-purchased: (+ (get total-purchased current-balance) amount),
        last-purchase-block: stacks-block-height
      })
    )
    
    (var-set total-credits-issued (+ (var-get total-credits-issued) credits-to-add))
    (var-set protocol-treasury (+ (var-get protocol-treasury) fee))
    
    (ok credits-to-add)
  )
)

(define-public (book-session (therapist principal) (session-hash (buff 32)) (token (buff 32)))
  (let
    (
      (patient tx-sender)
      (therapist-profile (unwrap! (map-get? therapist-profiles therapist) err-not-found))
      (patient-balance (unwrap! (map-get? patient-balances patient) err-not-found))
      (session-price (get session-price therapist-profile))
      (session-id (var-get next-session-id))
    )
    (asserts! (not (var-get protocol-paused)) err-paused)
    (asserts! (get verified therapist-profile) err-not-verified)
    (asserts! (>= (get credits patient-balance) session-price) err-insufficient-balance)
    (asserts! (is-none (map-get? session-tokens token)) err-already-exists)
    
    (map-set patient-balances patient
      (merge patient-balance {
        credits: (- (get credits patient-balance) session-price),
        total-spent: (+ (get total-spent patient-balance) session-price)
      })
    )
    
    (map-set session-records session-id {
      patient: patient,
      therapist: therapist,
      credits-paid: session-price,
      session-hash: session-hash,
      booked-at-block: stacks-block-height,
      completed: false,
      completed-at-block: u0,
      refunded: false
    })
    
    (map-set session-tokens token {
      session-id: session-id,
      valid: true,
      used: false
    })
    
    (map-set patient-session-ids 
      { patient: patient, index: (get sessions-attended patient-balance) }
      session-id)
    
    (map-set therapist-session-ids
      { therapist: therapist, index: (get total-sessions therapist-profile) }
      session-id)
    
    (var-set next-session-id (+ session-id u1))
    
    (ok session-id)
  )
)

(define-public (request-refund (session-id uint))
  (let
    (
      (patient tx-sender)
      (session (unwrap! (map-get? session-records session-id) err-not-found))
      (patient-balance (unwrap! (map-get? patient-balances patient) err-not-found))
      (therapist-profile (unwrap! (map-get? therapist-profiles (get therapist session)) err-not-found))
    )
    (asserts! (is-eq patient (get patient session)) err-unauthorized)
    (asserts! (not (get completed session)) err-session-used)
    (asserts! (not (get refunded session)) err-already-exists)
    
    (map-set session-records session-id
      (merge session { refunded: true })
    )
    
    (map-set patient-balances patient
      (merge patient-balance {
        credits: (+ (get credits patient-balance) (get credits-paid session)),
        total-spent: (- (get total-spent patient-balance) (get credits-paid session))
      })
    )
    
    (ok true)
  )
)

(define-public (transfer-credits (recipient principal) (amount uint))
  (let
    (
      (sender tx-sender)
      (sender-balance (unwrap! (map-get? patient-balances sender) err-not-found))
      (recipient-balance (default-to 
        { credits: u0, total-purchased: u0, total-spent: u0, sessions-attended: u0, last-purchase-block: u0 }
        (map-get? patient-balances recipient)))
    )
    (asserts! (not (var-get protocol-paused)) err-paused)
    (asserts! (>= (get credits sender-balance) amount) err-insufficient-balance)
    (asserts! (> amount u0) err-invalid-amount)
    
    (map-set patient-balances sender
      (merge sender-balance {
        credits: (- (get credits sender-balance) amount)
      })
    )
    
    (map-set patient-balances recipient
      (merge recipient-balance {
        credits: (+ (get credits recipient-balance) amount)
      })
    )
    
    (ok true)
  )
)

;; Therapist Functions

(define-public (register-therapist (session-price uint) (specialization-hash (buff 32)))
  (let
    (
      (therapist tx-sender)
    )
    (asserts! (is-none (map-get? therapist-profiles therapist)) err-already-exists)
    (asserts! (and (>= session-price min-session-price) (<= session-price max-session-price)) err-invalid-price)
    
    (map-set therapist-profiles therapist {
      verified: false,
      session-price: session-price,
      total-sessions: u0,
      total-earnings: u0,
      pending-earnings: u0,
      registration-block: stacks-block-height,
      specialization-hash: specialization-hash
    })
    
    (var-set therapist-count (+ (var-get therapist-count) u1))
    
    (ok true)
  )
)

(define-public (update-session-price (new-price uint))
  (let
    (
      (therapist tx-sender)
      (profile (unwrap! (map-get? therapist-profiles therapist) err-not-found))
    )
    (asserts! (and (>= new-price min-session-price) (<= new-price max-session-price)) err-invalid-price)
    
    (map-set therapist-profiles therapist
      (merge profile { session-price: new-price })
    )
    
    (ok true)
  )
)

(define-public (complete-session (session-id uint) (token (buff 32)))
  (let
    (
      (therapist tx-sender)
      (session (unwrap! (map-get? session-records session-id) err-not-found))
      (token-data (unwrap! (map-get? session-tokens token) err-not-found))
      (therapist-profile (unwrap! (map-get? therapist-profiles therapist) err-not-found))
      (patient-balance (unwrap! (map-get? patient-balances (get patient session)) err-not-found))
    )
    (asserts! (is-eq therapist (get therapist session)) err-unauthorized)
    (asserts! (not (get completed session)) err-session-used)
    (asserts! (not (get refunded session)) err-session-invalid)
    (asserts! (is-eq (get session-id token-data) session-id) err-session-invalid)
    (asserts! (get valid token-data) err-session-invalid)
    (asserts! (not (get used token-data)) err-session-used)
    (asserts! (<= (- stacks-block-height (get booked-at-block session)) session-validity-blocks) err-session-expired)
    
    (map-set session-records session-id
      (merge session {
        completed: true,
        completed-at-block: stacks-block-height
      })
    )
    
    (map-set session-tokens token
      (merge token-data { used: true })
    )
    
    (map-set therapist-profiles therapist
      (merge therapist-profile {
        total-sessions: (+ (get total-sessions therapist-profile) u1),
        pending-earnings: (+ (get pending-earnings therapist-profile) (get credits-paid session))
      })
    )
    
    (map-set patient-balances (get patient session)
      (merge patient-balance {
        sessions-attended: (+ (get sessions-attended patient-balance) u1)
      })
    )
    
    (var-set total-sessions-completed (+ (var-get total-sessions-completed) u1))
    
    (ok true)
  )
)

(define-public (withdraw-earnings)
  (let
    (
      (therapist tx-sender)
      (profile (unwrap! (map-get? therapist-profiles therapist) err-not-found))
      (amount (get pending-earnings profile))
    )
    (asserts! (> amount u0) err-insufficient-balance)
    
    (try! (as-contract (stx-transfer? amount tx-sender therapist)))
    
    (map-set therapist-profiles therapist
      (merge profile {
        pending-earnings: u0,
        total-earnings: (+ (get total-earnings profile) amount)
      })
    )
    
    (ok amount)
  )
)

;; Admin Functions

(define-public (verify-therapist (therapist principal))
  (let
    (
      (profile (unwrap! (map-get? therapist-profiles therapist) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set therapist-profiles therapist
      (merge profile { verified: true })
    )
    
    (ok true)
  )
)

(define-public (revoke-therapist-verification (therapist principal))
  (let
    (
      (profile (unwrap! (map-get? therapist-profiles therapist) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set therapist-profiles therapist
      (merge profile { verified: false })
    )
    
    (ok true)
  )
)

(define-public (toggle-protocol-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set protocol-paused (not (var-get protocol-paused)))
    (ok (var-get protocol-paused))
  )
)

(define-public (withdraw-protocol-fees (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= amount (var-get protocol-treasury)) err-insufficient-balance)
    
    (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
    (var-set protocol-treasury (- (var-get protocol-treasury) amount))
    
    (ok amount)
  )
)

;; title: therapy-access
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

