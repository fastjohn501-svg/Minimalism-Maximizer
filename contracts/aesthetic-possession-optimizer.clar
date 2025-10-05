;; Aesthetic Possession Optimizer
;; Contract for curating the perfect 47 items that represent your entire personality
;; Manages minimalist possession registry, authenticity validation, and personality mapping

;; Constants
(define-constant ERR_NOT_AUTHORIZED u100)
(define-constant ERR_ALREADY_EXISTS u101)
(define-constant ERR_NOT_FOUND u102)
(define-constant ERR_INVALID_PRICE u103)
(define-constant ERR_COLLECTION_FULL u104)
(define-constant ERR_INVALID_TRAITS u105)
(define-constant ERR_INSUFFICIENT_BALANCE u106)
(define-constant MAX_POSSESSIONS u47)
(define-constant MIN_POSSESSION_VALUE u100000) ;; 0.1 STX in micro-STX
(define-constant CONTRACT_OWNER tx-sender)

;; Data Structures
(define-map possessions
  { owner: principal, possession-id: uint }
  {
    name: (string-ascii 100),
    description: (string-ascii 500),
    value: uint,
    authenticity-score: uint,
    personality-traits: (list 10 (string-ascii 50)),
    purchase-timestamp: uint,
    validation-status: (string-ascii 20),
    category: (string-ascii 50)
  }
)

(define-map user-collections
  { owner: principal }
  {
    possession-count: uint,
    total-value: uint,
    personality-score: uint,
    authenticity-rating: uint,
    last-optimization: uint
  }
)

(define-map possession-counter
  { owner: principal }
  { next-id: uint }
)

(define-map authenticity-validators
  { validator: principal }
  {
    reputation: uint,
    validations-completed: uint,
    active: bool
  }
)

(define-map personality-traits-registry
  { trait: (string-ascii 50) }
  {
    weight: uint,
    category: (string-ascii 30),
    description: (string-ascii 200)
  }
)

;; Data Variables
(define-data-var total-possessions uint u0)
(define-data-var total-users uint u0)
(define-data-var platform-fee uint u5000) ;; 0.005 STX

;; Private Functions
(define-private (get-next-possession-id (owner principal))
  (match (map-get? possession-counter { owner: owner })
    counter (get next-id counter)
    u1
  )
)

(define-private (increment-possession-counter (owner principal))
  (let ((current-id (get-next-possession-id owner)))
    (map-set possession-counter
      { owner: owner }
      { next-id: (+ current-id u1) }
    )
    current-id
  )
)

(define-private (calculate-authenticity-score 
  (value uint) 
  (traits (list 10 (string-ascii 50)))
  (category (string-ascii 50))
)
  (let (
    (base-score (if (>= value u1000000) u80 u60))
    (trait-bonus (* (len traits) u5))
    (category-bonus (if (is-eq category "essential") u20 u10))
  )
    (+ base-score trait-bonus category-bonus)
  )
)

(define-private (calculate-personality-score (traits (list 10 (string-ascii 50))))
  (fold trait-weight-sum traits u0)
)

(define-private (trait-weight-sum (trait (string-ascii 50)) (acc uint))
  (match (map-get? personality-traits-registry { trait: trait })
    trait-data (+ acc (get weight trait-data))
    acc
  )
)

(define-private (is-trait-valid (trait (string-ascii 50)))
  (is-some (map-get? personality-traits-registry { trait: trait }))
)

(define-private (validate-all-traits (traits (list 10 (string-ascii 50))))
  (fold validate-trait-and traits true)
)

(define-private (validate-trait-and (trait (string-ascii 50)) (acc bool))
  (and acc (is-trait-valid trait))
)

(define-private (update-user-collection-stats (owner principal))
  (let (
    (current-stats (default-to 
      { possession-count: u0, total-value: u0, personality-score: u0, authenticity-rating: u0, last-optimization: u0 }
      (map-get? user-collections { owner: owner })
    ))
    (new-count (+ (get possession-count current-stats) u1))
  )
    (map-set user-collections
      { owner: owner }
      (merge current-stats { possession-count: new-count, last-optimization: stacks-block-height })
    )
  )
)

;; Public Functions

;; Initialize personality traits registry
(define-public (initialize-trait (trait (string-ascii 50)) (weight uint) (category (string-ascii 30)) (description (string-ascii 200)))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) (err ERR_NOT_AUTHORIZED))
    (ok (map-set personality-traits-registry
      { trait: trait }
      {
        weight: weight,
        category: category,
        description: description
      }
    ))
  )
)

;; Register a new possession
(define-public (register-possession 
  (name (string-ascii 100))
  (description (string-ascii 500))
  (value uint)
  (traits (list 10 (string-ascii 50)))
  (category (string-ascii 50))
)
  (let (
    (possession-id (increment-possession-counter tx-sender))
    (current-count (default-to u0 
      (get possession-count (map-get? user-collections { owner: tx-sender }))
    ))
    (authenticity-score (calculate-authenticity-score value traits category))
  )
    (asserts! (< current-count MAX_POSSESSIONS) (err ERR_COLLECTION_FULL))
    (asserts! (>= value MIN_POSSESSION_VALUE) (err ERR_INVALID_PRICE))
    (asserts! (validate-all-traits traits) (err ERR_INVALID_TRAITS))
    
    ;; Transfer platform fee
    (try! (stx-transfer? (var-get platform-fee) tx-sender CONTRACT_OWNER))
    
    (map-set possessions
      { owner: tx-sender, possession-id: possession-id }
      {
        name: name,
        description: description,
        value: value,
        authenticity-score: authenticity-score,
        personality-traits: traits,
        purchase-timestamp: stacks-block-height,
        validation-status: "pending",
        category: category
      }
    )
    
    (update-user-collection-stats tx-sender)
    (var-set total-possessions (+ (var-get total-possessions) u1))
    
    (ok possession-id)
  )
)

;; Validate authenticity of a possession
(define-public (validate-authenticity 
  (owner principal)
  (possession-id uint)
  (validation-status (string-ascii 20))
)
  (let (
    (possession-key { owner: owner, possession-id: possession-id })
    (possession-data (unwrap! (map-get? possessions possession-key) (err ERR_NOT_FOUND)))
    (validator-data (map-get? authenticity-validators { validator: tx-sender }))
  )
    (asserts! (is-some validator-data) (err ERR_NOT_AUTHORIZED))
    (asserts! (get active (unwrap-panic validator-data)) (err ERR_NOT_AUTHORIZED))
    
    (map-set possessions
      possession-key
      (merge possession-data { validation-status: validation-status })
    )
    
    ;; Update validator stats
    (map-set authenticity-validators
      { validator: tx-sender }
      (merge (unwrap-panic validator-data) 
        { validations-completed: (+ (get validations-completed (unwrap-panic validator-data)) u1) }
      )
    )
    
    (ok true)
  )
)

;; Optimize collection for maximum personality alignment
(define-public (optimize-collection)
  (let (
    (current-stats (unwrap! (map-get? user-collections { owner: tx-sender }) (err ERR_NOT_FOUND)))
    (total-score (calculate-collection-personality-score tx-sender))
    (authenticity-rating (calculate-collection-authenticity tx-sender))
  )
    (map-set user-collections
      { owner: tx-sender }
      (merge current-stats {
        personality-score: total-score,
        authenticity-rating: authenticity-rating,
        last-optimization: stacks-block-height
      })
    )
    (ok { personality-score: total-score, authenticity-rating: authenticity-rating })
  )
)

;; Get personality score for user's collection
(define-public (get-personality-score (owner principal))
  (ok (match (map-get? user-collections { owner: owner })
    stats (get personality-score stats)
    u0
  ))
)

;; Register as authenticity validator
(define-public (register-validator)
  (begin
    (map-set authenticity-validators
      { validator: tx-sender }
      {
        reputation: u100,
        validations-completed: u0,
        active: true
      }
    )
    (ok true)
  )
)

;; Read-only Functions

;; Get possession details
(define-read-only (get-possession (owner principal) (possession-id uint))
  (map-get? possessions { owner: owner, possession-id: possession-id })
)

;; Get user collection summary
(define-read-only (get-user-collection (owner principal))
  (map-get? user-collections { owner: owner })
)

;; Calculate total personality score for collection
(define-read-only (calculate-collection-personality-score (owner principal))
  (let (
    (collection-stats (default-to 
      { possession-count: u0, total-value: u0, personality-score: u0, authenticity-rating: u0, last-optimization: u0 }
      (map-get? user-collections { owner: owner })
    ))
  )
    ;; Simplified calculation - in practice would iterate through all possessions
    (get personality-score collection-stats)
  )
)

;; Calculate collection authenticity rating
(define-read-only (calculate-collection-authenticity (owner principal))
  (let (
    (collection-stats (default-to 
      { possession-count: u0, total-value: u0, personality-score: u0, authenticity-rating: u0, last-optimization: u0 }
      (map-get? user-collections { owner: owner })
    ))
  )
    ;; Simplified calculation - in practice would iterate through all possessions
    (if (> (get possession-count collection-stats) u0) u85 u0)
  )
)

;; Get platform statistics
(define-read-only (get-platform-stats)
  {
    total-possessions: (var-get total-possessions),
    total-users: (var-get total-users),
    platform-fee: (var-get platform-fee)
  }
)

;; Admin function to update platform fee
(define-public (update-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) (err ERR_NOT_AUTHORIZED))
    (ok (var-set platform-fee new-fee))
  )
)

