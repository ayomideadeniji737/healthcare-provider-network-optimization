;; Provider Network Optimizer Contract
;; Optimizes patient referrals across provider networks, manages capacity allocation
;; and resource sharing, automates provider payments and quality tracking

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u401))
(define-constant ERR-INSUFFICIENT-CAPACITY (err u402))
(define-constant ERR-INVALID-PROVIDER (err u403))
(define-constant ERR-PROVIDER-NOT-FOUND (err u404))
(define-constant ERR-REFERRAL-NOT-FOUND (err u405))
(define-constant ERR-INVALID-AMOUNT (err u406))
(define-constant ERR-INSUFFICIENT-PAYMENT (err u407))
(define-constant ERR-RESOURCE-NOT-AVAILABLE (err u408))
(define-constant ERR-INVALID-QUALITY-SCORE (err u409))
(define-constant ERR-REFERRAL-EXPIRED (err u410))

;; Data Variables
(define-data-var next-provider-id uint u1)
(define-data-var next-referral-id uint u1)
(define-data-var next-resource-id uint u1)
(define-data-var network-fee-percentage uint u150) ;; 1.5% network fee
(define-data-var min-quality-score uint u75) ;; Minimum quality score for referrals

;; Data Maps
;; Provider Registry
(define-map healthcare-providers
  { provider-id: uint }
  {
    name: (string-ascii 64),
    specialization: (string-ascii 32),
    location: (string-ascii 64),
    owner: principal,
    capacity: uint,
    available-capacity: uint,
    quality-score: uint,
    total-referrals: uint,
    total-revenue: uint,
    is-active: bool,
    created-at: uint
  }
)

;; Patient Referrals
(define-map patient-referrals
  { referral-id: uint }
  {
    patient-id: (string-ascii 32),
    referring-provider: uint,
    target-provider: uint,
    specialization-needed: (string-ascii 32),
    urgency-level: uint,
    referral-fee: uint,
    status: (string-ascii 16),
    created-at: uint,
    completed-at: (optional uint),
    quality-rating: (optional uint)
  }
)

;; Resource Sharing
(define-map shared-resources
  { resource-id: uint }
  {
    resource-type: (string-ascii 32),
    owner-provider: uint,
    borrower-provider: (optional uint),
    daily-rate: uint,
    availability-start: uint,
    availability-end: uint,
    is-available: bool,
    total-usage-hours: uint
  }
)

;; Provider Quality Metrics
(define-map quality-metrics
  { provider-id: uint, metric-period: uint }
  {
    patient-satisfaction: uint,
    outcome-success-rate: uint,
    referral-completion-rate: uint,
    average-wait-time: uint,
    last-updated: uint
  }
)

;; Network Payments
(define-map pending-payments
  { provider-id: uint, payment-period: uint }
  {
    total-earned: uint,
    referral-bonuses: uint,
    quality-bonuses: uint,
    resource-sharing-income: uint,
    network-fees-owed: uint,
    is-paid: bool
  }
)

;; Resource Bookings
(define-map resource-bookings
  { resource-id: uint, booking-period: uint }
  {
    borrower-provider: uint,
    start-time: uint,
    end-time: uint,
    total-cost: uint,
    is-active: bool
  }
)

;; Provider Network Stats
(define-map network-statistics
  { stat-period: uint }
  {
    total-referrals: uint,
    successful-referrals: uint,
    average-quality-score: uint,
    total-resource-sharing: uint,
    network-efficiency-score: uint
  }
)

;; Private Functions
(define-private (calculate-referral-fee (urgency uint) (distance uint) (quality-score uint))
  (let (
    (base-fee u1000000) ;; 1 STX base fee
    (urgency-multiplier (if (> urgency u8) u150 u100)) ;; 50% increase for high urgency
    (distance-fee (* distance u10000)) ;; Distance-based fee
    (quality-bonus (if (> quality-score u90) u200000 u0)) ;; Quality bonus
  )
    (+ base-fee (/ (* base-fee urgency-multiplier) u100) distance-fee quality-bonus)
  )
)

(define-private (update-provider-quality (provider-id uint) (new-rating uint))
  (let (
    (provider (unwrap! (get-provider provider-id) (err ERR-PROVIDER-NOT-FOUND)))
    (current-referrals (get total-referrals provider))
    (current-quality (get quality-score provider))
    (new-quality (if (is-eq current-referrals u0) 
                    new-rating
                    (/ (+ (* current-quality current-referrals) new-rating) (+ current-referrals u1))))
  )
    (map-set healthcare-providers
      { provider-id: provider-id }
      (merge provider {
        quality-score: new-quality,
        total-referrals: (+ current-referrals u1)
      })
    )
    (ok new-quality)
  )
)

(define-private (find-best-provider (specialization (string-ascii 32)) (max-distance uint))
  ;; Simplified provider matching - in real implementation would iterate through providers
  ;; For this demo, returns provider ID 1 if it exists
  (if (is-some (get-provider u1))
    (ok u1)
    (err ERR-PROVIDER-NOT-FOUND)
  )
)

(define-private (get-current-period)
  ;; Returns current period based on block height (e.g., weekly periods)
  (/ block-height u1008) ;; Approximately weekly periods
)

;; Read-only Functions
(define-read-only (get-provider (provider-id uint))
  (map-get? healthcare-providers { provider-id: provider-id })
)

(define-read-only (get-referral (referral-id uint))
  (map-get? patient-referrals { referral-id: referral-id })
)

(define-read-only (get-resource (resource-id uint))
  (map-get? shared-resources { resource-id: resource-id })
)

(define-read-only (get-provider-quality (provider-id uint) (metric-period uint))
  (map-get? quality-metrics { provider-id: provider-id, metric-period: metric-period })
)

(define-read-only (get-pending-payment (provider-id uint) (payment-period uint))
  (map-get? pending-payments { provider-id: provider-id, payment-period: payment-period })
)

(define-read-only (get-network-stats (stat-period uint))
  (map-get? network-statistics { stat-period: stat-period })
)

(define-read-only (calculate-referral-cost (urgency uint) (distance uint) (quality-score uint))
  (ok (calculate-referral-fee urgency distance quality-score))
)

(define-read-only (get-provider-capacity (provider-id uint))
  (match (get-provider provider-id)
    provider (ok {
      total-capacity: (get capacity provider),
      available-capacity: (get available-capacity provider),
      utilization-rate: (if (> (get capacity provider) u0)
                          (/ (* (- (get capacity provider) (get available-capacity provider)) u100)
                             (get capacity provider))
                          u0)
    })
    (err ERR-PROVIDER-NOT-FOUND)
  )
)

;; Public Functions

;; Register a new healthcare provider
(define-public (register-provider
  (name (string-ascii 64))
  (specialization (string-ascii 32))
  (location (string-ascii 64))
  (capacity uint)
)
  (let (
    (provider-id (var-get next-provider-id))
    (provider-owner tx-sender)
  )
    (asserts! (> capacity u0) (err ERR-INVALID-AMOUNT))
    (asserts! (< (len name) u65) (err ERR-INVALID-AMOUNT))
    (asserts! (< (len specialization) u33) (err ERR-INVALID-AMOUNT))
    
    ;; Register the provider
    (map-set healthcare-providers
      { provider-id: provider-id }
      {
        name: name,
        specialization: specialization,
        location: location,
        owner: provider-owner,
        capacity: capacity,
        available-capacity: capacity,
        quality-score: u80, ;; Starting quality score
        total-referrals: u0,
        total-revenue: u0,
        is-active: true,
        created-at: block-height
      }
    )
    
    ;; Increment next provider ID
    (var-set next-provider-id (+ provider-id u1))
    
    (ok provider-id)
  )
)

;; Create a patient referral
(define-public (create-referral
  (patient-id (string-ascii 32))
  (referring-provider uint)
  (specialization-needed (string-ascii 32))
  (urgency-level uint)
  (max-distance uint)
)
  (let (
    (referral-id (var-get next-referral-id))
    (target-provider (unwrap! (find-best-provider specialization-needed max-distance)
                              (err ERR-PROVIDER-NOT-FOUND)))
    (provider (unwrap! (get-provider target-provider) (err ERR-PROVIDER-NOT-FOUND)))
    (referral-fee (calculate-referral-fee urgency-level max-distance (get quality-score provider)))
  )
    (asserts! (> urgency-level u0) (err ERR-INVALID-AMOUNT))
    (asserts! (<= urgency-level u10) (err ERR-INVALID-AMOUNT))
    (asserts! (> (get available-capacity provider) u0) (err ERR-INSUFFICIENT-CAPACITY))
    (asserts! (get is-active provider) (err ERR-INVALID-PROVIDER))
    
    ;; Transfer referral fee from sender
    (unwrap! (stx-transfer? referral-fee tx-sender (get owner provider)) (err ERR-INSUFFICIENT-PAYMENT))
    
    ;; Create the referral
    (map-set patient-referrals
      { referral-id: referral-id }
      {
        patient-id: patient-id,
        referring-provider: referring-provider,
        target-provider: target-provider,
        specialization-needed: specialization-needed,
        urgency-level: urgency-level,
        referral-fee: referral-fee,
        status: "pending",
        created-at: block-height,
        completed-at: none,
        quality-rating: none
      }
    )
    
    ;; Reduce target provider capacity
    (map-set healthcare-providers
      { provider-id: target-provider }
      (merge provider { available-capacity: (- (get available-capacity provider) u1) })
    )
    
    ;; Increment next referral ID
    (var-set next-referral-id (+ referral-id u1))
    
    (ok referral-id)
  )
)

;; Complete a referral with quality rating
(define-public (complete-referral (referral-id uint) (quality-rating uint))
  (let (
    (referral (unwrap! (get-referral referral-id) (err ERR-REFERRAL-NOT-FOUND)))
    (provider (unwrap! (get-provider (get target-provider referral))
                       (err ERR-PROVIDER-NOT-FOUND)))
  )
    (asserts! (is-eq tx-sender (get owner provider)) (err ERR-NOT-AUTHORIZED))
    (asserts! (is-eq (get status referral) "pending") (err ERR-INVALID-AMOUNT))
    (asserts! (>= quality-rating u1) (err ERR-INVALID-QUALITY-SCORE))
    (asserts! (<= quality-rating u100) (err ERR-INVALID-QUALITY-SCORE))
    
    ;; Update referral status
    (map-set patient-referrals
      { referral-id: referral-id }
      (merge referral {
        status: "completed",
        completed-at: (some block-height),
        quality-rating: (some quality-rating)
      })
    )
    
    ;; Update provider quality score
    (try! (update-provider-quality (get target-provider referral) quality-rating))
    
    ;; Restore provider capacity
    (map-set healthcare-providers
      { provider-id: (get target-provider referral) }
      (merge provider {
        available-capacity: (+ (get available-capacity provider) u1),
        total-revenue: (+ (get total-revenue provider) (get referral-fee referral))
      })
    )
    
    (ok true)
  )
)

;; Share a resource (equipment, staff, facility)
(define-public (share-resource
  (resource-type (string-ascii 32))
  (daily-rate uint)
  (availability-start uint)
  (availability-end uint)
)
  (let (
    (resource-id (var-get next-resource-id))
    (owner-provider-result (get-provider-by-owner tx-sender))
  )
    (asserts! (> daily-rate u0) (err ERR-INVALID-AMOUNT))
    (asserts! (< availability-start availability-end) (err ERR-INVALID-AMOUNT))
    (asserts! (is-some owner-provider-result) (err ERR-PROVIDER-NOT-FOUND))
    
    (let ((owner-provider (unwrap-panic owner-provider-result)))
      ;; Create the shared resource
      (map-set shared-resources
        { resource-id: resource-id }
        {
          resource-type: resource-type,
          owner-provider: owner-provider,
          borrower-provider: none,
          daily-rate: daily-rate,
          availability-start: availability-start,
          availability-end: availability-end,
          is-available: true,
          total-usage-hours: u0
        }
      )
      
      ;; Increment next resource ID
      (var-set next-resource-id (+ resource-id u1))
      
      (ok resource-id)
    )
  )
)

;; Book a shared resource
(define-public (book-resource (resource-id uint) (duration-hours uint))
  (let (
    (resource (unwrap! (get-resource resource-id) (err ERR-RESOURCE-NOT-AVAILABLE)))
    (borrower-provider-result (get-provider-by-owner tx-sender))
    (total-cost (* (get daily-rate resource) (/ duration-hours u24)))
    (owner-provider (unwrap! (get-provider (get owner-provider resource))
                             (err ERR-PROVIDER-NOT-FOUND)))
  )
    (asserts! (get is-available resource) (err ERR-RESOURCE-NOT-AVAILABLE))
    (asserts! (> duration-hours u0) (err ERR-INVALID-AMOUNT))
    (asserts! (is-some borrower-provider-result) (err ERR-PROVIDER-NOT-FOUND))
    
    (let ((borrower-provider (unwrap-panic borrower-provider-result)))
      ;; Transfer payment to resource owner
      (unwrap! (stx-transfer? total-cost tx-sender (get owner owner-provider))
               (err ERR-INSUFFICIENT-PAYMENT))
      
      ;; Update resource booking
      (map-set shared-resources
        { resource-id: resource-id }
        (merge resource {
          borrower-provider: (some borrower-provider),
          is-available: false,
          total-usage-hours: (+ (get total-usage-hours resource) duration-hours)
        })
      )
      
      (ok true)
    )
  )
)

;; Update provider capacity
(define-public (update-capacity (provider-id uint) (new-capacity uint))
  (let (
    (provider (unwrap! (get-provider provider-id) (err ERR-PROVIDER-NOT-FOUND)))
    (capacity-diff (if (> new-capacity (get capacity provider))
                     (- new-capacity (get capacity provider))
                     u0))
  )
    (asserts! (is-eq tx-sender (get owner provider)) (err ERR-NOT-AUTHORIZED))
    (asserts! (> new-capacity u0) (err ERR-INVALID-AMOUNT))
    
    (map-set healthcare-providers
      { provider-id: provider-id }
      (merge provider {
        capacity: new-capacity,
        available-capacity: (+ (get available-capacity provider) capacity-diff)
      })
    )
    
    (ok true)
  )
)

;; Release a booked resource
(define-public (release-resource (resource-id uint))
  (let (
    (resource (unwrap! (get-resource resource-id) (err ERR-RESOURCE-NOT-AVAILABLE)))
    (owner-provider (unwrap! (get-provider (get owner-provider resource))
                             (err ERR-PROVIDER-NOT-FOUND)))
  )
    (asserts! (is-eq tx-sender (get owner owner-provider)) (err ERR-NOT-AUTHORIZED))
    (asserts! (not (get is-available resource)) (err ERR-INVALID-AMOUNT))
    
    ;; Release the resource
    (map-set shared-resources
      { resource-id: resource-id }
      (merge resource {
        borrower-provider: none,
        is-available: true
      })
    )
    
    (ok true)
  )
)

;; Helper function to get provider by owner
(define-private (get-provider-by-owner (owner principal))
  ;; Simplified implementation - in real contract would iterate through providers
  ;; For this demo, assume provider ID 1 exists and check ownership
  (match (get-provider u1)
    provider (if (is-eq (get owner provider) owner) (some u1) none)
    none
  )
)
