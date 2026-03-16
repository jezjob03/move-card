;; MoveCard - Smart Mobility Card System
;; A unified city transport payment system on Stacks blockchain

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-unauthorized (err u100))
(define-constant err-card-not-found (err u101))
(define-constant err-insufficient-balance (err u102))
(define-constant err-invalid-card-type (err u103))
(define-constant err-card-suspended (err u104))
(define-constant err-card-expired (err u105))
(define-constant err-invalid-amount (err u106))
(define-constant err-ride-not-found (err u107))

;; Card type constants
(define-constant card-type-single-ride "single-ride")
(define-constant card-type-daily "daily")
(define-constant card-type-weekly "weekly")
(define-constant card-type-monthly "monthly")

;; Pricing constants (in micro-STX)
(define-constant min-balance u50)
(define-data-var base-fare uint u100)
(define-data-var total-revenue uint u0)
(define-data-var total-rides uint u0)
(define-data-var total-cards-issued uint u0)

;; Validity periods (in blocks, approximately)
(define-constant daily-validity u144)     ;; ~24 hours
(define-constant weekly-validity u1008)    ;; ~7 days
(define-constant monthly-validity u4320)   ;; ~30 days

;; Data Maps

;; Card information for each user
(define-map cards
  principal
  {
    balance: uint,
    card-type: (string-ascii 20),
    expiry-block: uint,
    is-active: bool,
    total-rides: uint,
    issued-at: uint
  }
)

;; Trip history tracking
(define-map trips
  uint
  {
    user: principal,
    route-id: (string-ascii 50),
    fare: uint,
    timestamp: uint,
    card-type: (string-ascii 20)
  }
)

;; User statistics
(define-map user-stats
  principal
  {
    lifetime-rides: uint,
    lifetime-spent: uint,
    last-ride-block: uint
  }
)

;; Read-only functions

(define-read-only (get-card-info (user principal))
  (map-get? cards user)
)

(define-read-only (get-card-balance (user principal))
  (match (map-get? cards user)
    card (ok (get balance card))
    err-card-not-found
  )
)

(define-read-only (get-trip-info (trip-id uint))
  (map-get? trips trip-id)
)

(define-read-only (get-user-stats (user principal))
  (map-get? user-stats user)
)

(define-read-only (get-base-fare)
  (ok (var-get base-fare))
)

(define-read-only (get-total-revenue)
  (ok (var-get total-revenue))
)

(define-read-only (get-total-rides)
  (ok (var-get total-rides))
)

(define-read-only (get-total-cards-issued)
  (ok (var-get total-cards-issued))
)

(define-read-only (is-card-active (user principal))
  (match (map-get? cards user)
    card (ok (get is-active card))
    err-card-not-found
  )
)

(define-read-only (is-card-expired (user principal))
  (match (map-get? cards user)
    card 
      (if (is-eq (get card-type card) card-type-single-ride)
        (ok false)
        (ok (>= stacks-block-height (get expiry-block card)))
      )
    err-card-not-found
  )
)

;; Private helper functions

(define-private (calculate-expiry-block (card-type (string-ascii 20)))
  (if (is-eq card-type card-type-daily)
    (+ stacks-block-height daily-validity)
    (if (is-eq card-type card-type-weekly)
      (+ stacks-block-height weekly-validity)
      (if (is-eq card-type card-type-monthly)
        (+ stacks-block-height monthly-validity)
        u0
      )
    )
  )
)

(define-private (is-valid-card-type (card-type (string-ascii 20)))
  (or 
    (is-eq card-type card-type-single-ride)
    (or
      (is-eq card-type card-type-daily)
      (or
        (is-eq card-type card-type-weekly)
        (is-eq card-type card-type-monthly)
      )
    )
  )
)

(define-private (update-user-statistics (user principal) (fare uint))
  (let
    (
      (current-stats (default-to 
        {lifetime-rides: u0, lifetime-spent: u0, last-ride-block: u0}
        (map-get? user-stats user)
      ))
    )
    (map-set user-stats user {
      lifetime-rides: (+ (get lifetime-rides current-stats) u1),
      lifetime-spent: (+ (get lifetime-spent current-stats) fare),
      last-ride-block: stacks-block-height
    })
  )
)

;; Public functions

;; Purchase a new mobility card
(define-public (purchase-card (card-type (string-ascii 20)) (initial-balance uint))
  (let
    (
      (user tx-sender)
      (expiry (calculate-expiry-block card-type))
    )
    (asserts! (is-valid-card-type card-type) err-invalid-card-type)
    (asserts! (>= initial-balance min-balance) err-invalid-amount)
    
    (try! (stx-transfer? initial-balance tx-sender (as-contract tx-sender)))
    
    (map-set cards user {
      balance: initial-balance,
      card-type: card-type,
      expiry-block: expiry,
      is-active: true,
      total-rides: u0,
      issued-at: stacks-block-height
    })
    
    (var-set total-cards-issued (+ (var-get total-cards-issued) u1))
    (ok true)
  )
)

;; Add balance to existing card
(define-public (add-balance (amount uint))
  (let
    (
      (user tx-sender)
      (card (unwrap! (map-get? cards user) err-card-not-found))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (get is-active card) err-card-suspended)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (map-set cards user (merge card {
      balance: (+ (get balance card) amount)
    }))
    
    (ok true)
  )
)

;; Validate and process a ride
(define-public (validate-ride (route-id (string-ascii 50)))
  (let
    (
      (user tx-sender)
      (card (unwrap! (map-get? cards user) err-card-not-found))
      (fare (var-get base-fare))
      (current-balance (get balance card))
      (trip-id (var-get total-rides))
    )
    ;; Validate card status
    (asserts! (get is-active card) err-card-suspended)
    
    ;; Check if card is expired (for time-based cards)
    (if (not (is-eq (get card-type card) card-type-single-ride))
      (asserts! (< stacks-block-height (get expiry-block card)) err-card-expired)
      true
    )
    
    ;; Check sufficient balance
    (asserts! (>= current-balance fare) err-insufficient-balance)
    
    ;; Deduct fare from balance
    (map-set cards user (merge card {
      balance: (- current-balance fare),
      total-rides: (+ (get total-rides card) u1)
    }))
    
    ;; Record the trip
    (map-set trips trip-id {
      user: user,
      route-id: route-id,
      fare: fare,
      timestamp: stacks-block-height,
      card-type: (get card-type card)
    })
    
    ;; Update global statistics
    (var-set total-rides (+ trip-id u1))
    (var-set total-revenue (+ (var-get total-revenue) fare))
    
    ;; Update user statistics
    (update-user-statistics user fare)
    
    (ok trip-id)
  )
)

;; Transfer balance between cards (requires both users to have cards)
(define-public (transfer-balance (recipient principal) (amount uint))
  (let
    (
      (sender tx-sender)
      (sender-card (unwrap! (map-get? cards sender) err-card-not-found))
      (recipient-card (unwrap! (map-get? cards recipient) err-card-not-found))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (get is-active sender-card) err-card-suspended)
    (asserts! (get is-active recipient-card) err-card-suspended)
    (asserts! (>= (get balance sender-card) amount) err-insufficient-balance)
    
    ;; Deduct from sender
    (map-set cards sender (merge sender-card {
      balance: (- (get balance sender-card) amount)
    }))
    
    ;; Add to recipient
    (map-set cards recipient (merge recipient-card {
      balance: (+ (get balance recipient-card) amount)
    }))
    
    (ok true)
  )
)

;; Administrative functions

;; Update base fare (contract owner only)
(define-public (update-fare-price (new-fare uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
    (asserts! (> new-fare u0) err-invalid-amount)
    (var-set base-fare new-fare)
    (ok true)
  )
)

;; Suspend a card (contract owner only)
(define-public (suspend-card (user principal))
  (let
    (
      (card (unwrap! (map-get? cards user) err-card-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
    
    (map-set cards user (merge card {
      is-active: false
    }))
    
    (ok true)
  )
)

;; Reactivate a suspended card (contract owner only)
(define-public (reactivate-card (user principal))
  (let
    (
      (card (unwrap! (map-get? cards user) err-card-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
    
    (map-set cards user (merge card {
      is-active: true
    }))
    
    (ok true)
  )
)

;; Extend card expiry (contract owner only)
(define-public (extend-card-expiry (user principal) (additional-blocks uint))
  (let
    (
      (card (unwrap! (map-get? cards user) err-card-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
    (asserts! (not (is-eq (get card-type card) card-type-single-ride)) err-invalid-card-type)
    
    (map-set cards user (merge card {
      expiry-block: (+ (get expiry-block card) additional-blocks)
    }))
    
    (ok true)
  )
)

;; Refund remaining balance (user can request, owner approves)
(define-public (refund-balance)
  (let
    (
      (user tx-sender)
      (card (unwrap! (map-get? cards user) err-card-not-found))
      (refund-amount (get balance card))
    )
    (asserts! (> refund-amount u0) err-insufficient-balance)
    
    ;; Transfer balance back to user
    (try! (as-contract (stx-transfer? refund-amount tx-sender user)))
    
    ;; Set balance to zero and deactivate card
    (map-set cards user (merge card {
      balance: u0,
      is-active: false
    }))
    
    (ok refund-amount)
  )
)

;; title: move-card-core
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

