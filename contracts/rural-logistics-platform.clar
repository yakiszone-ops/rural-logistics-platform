;; Rural Market Logistics Platform
;; A smart contract system for managing truck deliveries and automated driver payments

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-status (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-insufficient-payment (err u105))
(define-constant err-invalid-driver (err u106))
(define-constant err-delivery-expired (err u107))
(define-constant err-invalid-params (err u108))

;; Delivery status codes
(define-constant status-pending u1)
(define-constant status-assigned u2)
(define-constant status-in-transit u3)
(define-constant status-completed u4)
(define-constant status-cancelled u5)

;; Data Variables
(define-data-var delivery-nonce uint u0)
(define-data-var route-nonce uint u0)
(define-data-var platform-fee-percentage uint u2)
(define-data-var total-deliveries-completed uint u0)
(define-data-var total-revenue uint u0)

;; Data Maps

;; Driver registry with vehicle and performance data
(define-map drivers
  principal
  {
    vehicle-type: (string-ascii 50),
    license-number: (string-ascii 30),
    capacity-kg: uint,
    total-deliveries: uint,
    total-earnings: uint,
    rating-sum: uint,
    rating-count: uint,
    is-active: bool,
    registered-at: uint
  }
)

;; Delivery records
(define-map deliveries
  uint
  {
    requester: principal,
    driver: (optional principal),
    pickup-location: (string-ascii 100),
    dropoff-location: (string-ascii 100),
    cargo-description: (string-ascii 200),
    weight-kg: uint,
    distance-km: uint,
    payment-amount: uint,
    platform-fee: uint,
    driver-payout: uint,
    deadline-block: uint,
    status: uint,
    created-at: uint,
    assigned-at: uint,
    completed-at: uint,
    bonus-eligible: bool
  }
)

;; Route definitions for common delivery paths
(define-map routes
  uint
  {
    origin: (string-ascii 100),
    destination: (string-ascii 100),
    distance-km: uint,
    base-fare: uint,
    delivery-count: uint,
    active: bool
  }
)

;; Route lookup by location pair
(define-map route-lookup
  { origin: (string-ascii 100), destination: (string-ascii 100) }
  uint
)

;; Driver availability status
(define-map driver-availability
  principal
  { available: bool, current-delivery: (optional uint) }
)

;; Escrow for delivery payments
(define-map delivery-escrow
  uint
  { amount: uint, locked: bool }
)

;; Performance tracking
(define-map driver-monthly-stats
  { driver: principal, month: uint, year: uint }
  { deliveries: uint, earnings: uint, on-time: uint }
)

;; Private Functions

(define-private (calculate-platform-fee (amount uint))
  (/ (* amount (var-get platform-fee-percentage)) u100)
)

(define-private (calculate-driver-payout (total-amount uint))
  (let
    (
      (fee (calculate-platform-fee total-amount))
    )
    (- total-amount fee)
  )
)

(define-private (is-delivery-expired (deadline uint))
  (> stacks-block-height deadline)
)

(define-private (get-current-month)
  (/ stacks-block-height u4320) ;; Approximate blocks per month
)

(define-private (get-current-year)
  (/ stacks-block-height u51840) ;; Approximate blocks per year
)

;; Read-only Functions

(define-read-only (get-driver-info (driver principal))
  (ok (map-get? drivers driver))
)

(define-read-only (get-delivery-info (delivery-id uint))
  (ok (map-get? deliveries delivery-id))
)

(define-read-only (get-route-info (route-id uint))
  (ok (map-get? routes route-id))
)

(define-read-only (get-route-by-locations (origin (string-ascii 100)) (destination (string-ascii 100)))
  (match (map-get? route-lookup { origin: origin, destination: destination })
    route-id (ok (map-get? routes route-id))
    (ok none)
  )
)

(define-read-only (get-driver-availability (driver principal))
  (ok (map-get? driver-availability driver))
)

(define-read-only (get-driver-earnings (driver principal))
  (match (map-get? drivers driver)
    driver-data (ok (get total-earnings driver-data))
    err-not-found
  )
)

(define-read-only (get-driver-rating (driver principal))
  (match (map-get? drivers driver)
    driver-data
      (if (> (get rating-count driver-data) u0)
        (ok (/ (get rating-sum driver-data) (get rating-count driver-data)))
        (ok u0)
      )
    err-not-found
  )
)

(define-read-only (get-platform-stats)
  (ok {
    total-deliveries: (var-get total-deliveries-completed),
    total-revenue: (var-get total-revenue),
    platform-fee-rate: (var-get platform-fee-percentage)
  })
)

(define-read-only (get-delivery-escrow-status (delivery-id uint))
  (ok (map-get? delivery-escrow delivery-id))
)

;; Public Functions

;; Admin: Register a new driver
(define-public (register-driver (driver principal) (vehicle-type (string-ascii 50)) (license (string-ascii 30)) (capacity uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? drivers driver)) err-already-exists)
    (asserts! (> capacity u0) err-invalid-params)
    
    (map-set drivers driver {
      vehicle-type: vehicle-type,
      license-number: license,
      capacity-kg: capacity,
      total-deliveries: u0,
      total-earnings: u0,
      rating-sum: u0,
      rating-count: u0,
      is-active: true,
      registered-at: stacks-block-height
    })
    
    (map-set driver-availability driver {
      available: true,
      current-delivery: none
    })
    
    (ok true)
  )
)

;; Admin: Create a delivery route
(define-public (create-route (origin (string-ascii 100)) (destination (string-ascii 100)) (distance uint) (fare uint))
  (let
    (
      (route-id (+ (var-get route-nonce) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (and (> distance u0) (> fare u0)) err-invalid-params)
    (asserts! (is-none (map-get? route-lookup { origin: origin, destination: destination })) err-already-exists)
    
    (map-set routes route-id {
      origin: origin,
      destination: destination,
      distance-km: distance,
      base-fare: fare,
      delivery-count: u0,
      active: true
    })
    
    (map-set route-lookup { origin: origin, destination: destination } route-id)
    (var-set route-nonce route-id)
    
    (ok route-id)
  )
)

;; Admin: Update route fare
(define-public (update-route-fare (route-id uint) (new-fare uint))
  (let
    (
      (route (unwrap! (map-get? routes route-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-fare u0) err-invalid-params)
    
    (map-set routes route-id (merge route { base-fare: new-fare }))
    (ok true)
  )
)

;; Admin: Update platform fee percentage
(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u10) err-invalid-params) ;; Max 10% fee
    (var-set platform-fee-percentage new-fee)
    (ok true)
  )
)

;; Market operator: Schedule a delivery
(define-public (schedule-delivery 
  (pickup (string-ascii 100)) 
  (dropoff (string-ascii 100)) 
  (cargo (string-ascii 200)) 
  (weight uint) 
  (distance uint) 
  (payment uint) 
  (deadline-hours uint))
  (let
    (
      (delivery-id (+ (var-get delivery-nonce) u1))
      (deadline (+ stacks-block-height (* deadline-hours u6))) ;; Approximate 10 min blocks
      (fee (calculate-platform-fee payment))
      (payout (calculate-driver-payout payment))
    )
    (asserts! (> payment u0) err-insufficient-payment)
    (asserts! (and (> weight u0) (> distance u0)) err-invalid-params)
    (asserts! (> deadline-hours u0) err-invalid-params)
    
    ;; Transfer payment to contract for escrow
    (try! (stx-transfer? payment tx-sender (as-contract tx-sender)))
    
    (map-set deliveries delivery-id {
      requester: tx-sender,
      driver: none,
      pickup-location: pickup,
      dropoff-location: dropoff,
      cargo-description: cargo,
      weight-kg: weight,
      distance-km: distance,
      payment-amount: payment,
      platform-fee: fee,
      driver-payout: payout,
      deadline-block: deadline,
      status: status-pending,
      created-at: stacks-block-height,
      assigned-at: u0,
      completed-at: u0,
      bonus-eligible: true
    })
    
    (map-set delivery-escrow delivery-id {
      amount: payment,
      locked: true
    })
    
    (var-set delivery-nonce delivery-id)
    (ok delivery-id)
  )
)

;; Driver: Accept a delivery assignment
(define-public (accept-delivery (delivery-id uint))
  (let
    (
      (delivery (unwrap! (map-get? deliveries delivery-id) err-not-found))
      (driver-data (unwrap! (map-get? drivers tx-sender) err-invalid-driver))
      (availability (unwrap! (map-get? driver-availability tx-sender) err-invalid-driver))
    )
    (asserts! (is-eq (get status delivery) status-pending) err-invalid-status)
    (asserts! (get is-active driver-data) err-unauthorized)
    (asserts! (get available availability) err-unauthorized)
    (asserts! (not (is-delivery-expired (get deadline-block delivery))) err-delivery-expired)
    (asserts! (>= (get capacity-kg driver-data) (get weight-kg delivery)) err-invalid-params)
    
    (map-set deliveries delivery-id (merge delivery {
      driver: (some tx-sender),
      status: status-assigned,
      assigned-at: stacks-block-height
    }))
    
    (map-set driver-availability tx-sender {
      available: false,
      current-delivery: (some delivery-id)
    })
    
    (ok true)
  )
)

;; Driver: Update delivery status to in-transit
(define-public (start-delivery (delivery-id uint))
  (let
    (
      (delivery (unwrap! (map-get? deliveries delivery-id) err-not-found))
    )
    (asserts! (is-eq (some tx-sender) (get driver delivery)) err-unauthorized)
    (asserts! (is-eq (get status delivery) status-assigned) err-invalid-status)
    
    (map-set deliveries delivery-id (merge delivery {
      status: status-in-transit
    }))
    
    (ok true)
  )
)

;; Driver: Mark delivery as complete
(define-public (complete-delivery (delivery-id uint))
  (let
    (
      (delivery (unwrap! (map-get? deliveries delivery-id) err-not-found))
    )
    (asserts! (is-eq (some tx-sender) (get driver delivery)) err-unauthorized)
    (asserts! (is-eq (get status delivery) status-in-transit) err-invalid-status)
    
    (map-set deliveries delivery-id (merge delivery {
      status: status-completed,
      completed-at: stacks-block-height
    }))
    
    (ok true)
  )
)

;; Market operator: Confirm delivery and release payment
(define-public (confirm-delivery (delivery-id uint))
  (let
    (
      (delivery (unwrap! (map-get? deliveries delivery-id) err-not-found))
      (driver (unwrap! (get driver delivery) err-invalid-driver))
      (driver-data (unwrap! (map-get? drivers driver) err-invalid-driver))
      (escrow (unwrap! (map-get? delivery-escrow delivery-id) err-not-found))
      (payout (get driver-payout delivery))
      (fee (get platform-fee delivery))
      (on-time (not (is-delivery-expired (get deadline-block delivery))))
      (bonus (if (and on-time (get bonus-eligible delivery)) (/ payout u10) u0))
      (final-payout (+ payout bonus))
      (month (get-current-month))
      (year (get-current-year))
    )
    (asserts! (is-eq tx-sender (get requester delivery)) err-unauthorized)
    (asserts! (is-eq (get status delivery) status-completed) err-invalid-status)
    (asserts! (get locked escrow) err-invalid-status)
    
    ;; Pay driver
    (try! (as-contract (stx-transfer? final-payout tx-sender driver)))
    
    ;; Update driver stats
    (map-set drivers driver (merge driver-data {
      total-deliveries: (+ (get total-deliveries driver-data) u1),
      total-earnings: (+ (get total-earnings driver-data) final-payout)
    }))
    
    ;; Update driver availability
    (map-set driver-availability driver {
      available: true,
      current-delivery: none
    })
    
    ;; Update monthly stats
    (match (map-get? driver-monthly-stats { driver: driver, month: month, year: year })
      stats (map-set driver-monthly-stats { driver: driver, month: month, year: year } {
        deliveries: (+ (get deliveries stats) u1),
        earnings: (+ (get earnings stats) final-payout),
        on-time: (if on-time (+ (get on-time stats) u1) (get on-time stats))
      })
      (map-set driver-monthly-stats { driver: driver, month: month, year: year } {
        deliveries: u1,
        earnings: final-payout,
        on-time: (if on-time u1 u0)
      })
    )
    
    ;; Unlock escrow
    (map-set delivery-escrow delivery-id {
      amount: u0,
      locked: false
    })
    
    ;; Update platform stats
    (var-set total-deliveries-completed (+ (var-get total-deliveries-completed) u1))
    (var-set total-revenue (+ (var-get total-revenue) fee))
    
    (ok final-payout)
  )
)

;; Market operator: Cancel a pending delivery
(define-public (cancel-delivery (delivery-id uint))
  (let
    (
      (delivery (unwrap! (map-get? deliveries delivery-id) err-not-found))
      (escrow (unwrap! (map-get? delivery-escrow delivery-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get requester delivery)) err-unauthorized)
    (asserts! (or (is-eq (get status delivery) status-pending) (is-eq (get status delivery) status-assigned)) err-invalid-status)
    
    ;; If driver was assigned, free them up
    (match (get driver delivery)
      assigned-driver (map-set driver-availability assigned-driver {
        available: true,
        current-delivery: none
      })
      true
    )
    
    ;; Refund payment
    (if (get locked escrow)
      (try! (as-contract (stx-transfer? (get amount escrow) tx-sender (get requester delivery))))
      false
    )
    
    (map-set deliveries delivery-id (merge delivery {
      status: status-cancelled
    }))
    
    (map-set delivery-escrow delivery-id {
      amount: u0,
      locked: false
    })
    
    (ok true)
  )
)

;; Market operator: Rate a driver after delivery
(define-public (rate-driver (driver principal) (rating uint))
  (let
    (
      (driver-data (unwrap! (map-get? drivers driver) err-invalid-driver))
    )
    (asserts! (<= rating u5) err-invalid-params)
    (asserts! (>= rating u1) err-invalid-params)
    
    (map-set drivers driver (merge driver-data {
      rating-sum: (+ (get rating-sum driver-data) rating),
      rating-count: (+ (get rating-count driver-data) u1)
    }))
    
    (ok true)
  )
)

;; Admin: Deactivate a driver
(define-public (deactivate-driver (driver principal))
  (let
    (
      (driver-data (unwrap! (map-get? drivers driver) err-invalid-driver))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set drivers driver (merge driver-data {
      is-active: false
    }))
    
    (ok true)
  )
)

;; Admin: Reactivate a driver
(define-public (reactivate-driver (driver principal))
  (let
    (
      (driver-data (unwrap! (map-get? drivers driver) err-invalid-driver))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set drivers driver (merge driver-data {
      is-active: true
    }))
    
    (ok true)
  )
)

;; Read-only: Get driver monthly statistics
(define-read-only (get-driver-monthly-stats (driver principal) (month uint) (year uint))
  (ok (map-get? driver-monthly-stats { driver: driver, month: month, year: year }))
)

;; Read-only: Check if driver can accept delivery
(define-read-only (can-driver-accept (driver principal) (delivery-id uint))
  (match (map-get? drivers driver)
    driver-data
      (match (map-get? deliveries delivery-id)
        delivery
          (ok (and
            (get is-active driver-data)
            (is-eq (get status delivery) status-pending)
            (>= (get capacity-kg driver-data) (get weight-kg delivery))
            (not (is-delivery-expired (get deadline-block delivery)))
          ))
        err-not-found
      )
    err-invalid-driver
  )
)

;; title: rural-logistics-platform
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

