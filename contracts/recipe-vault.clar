;; Recipe Vault Smart Contract
;; Register culinary techniques and molecular gastronomy recipes as IP, manage licensing to restaurants and chefs,
;; automate royalty payments, verify technique authenticity, and track culinary innovation adoption

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u1))
(define-constant ERR_TECHNIQUE_NOT_FOUND (err u2))
(define-constant ERR_INVALID_PARAMETERS (err u3))
(define-constant ERR_LICENSE_NOT_FOUND (err u4))
(define-constant ERR_INSUFFICIENT_PAYMENT (err u5))
(define-constant ERR_ALREADY_LICENSED (err u6))
(define-constant ERR_CHEF_NOT_FOUND (err u7))
(define-constant ERR_RESTAURANT_NOT_FOUND (err u8))
(define-constant ERR_TECHNIQUE_ALREADY_EXISTS (err u9))

;; Technique categories
(define-constant CATEGORY_SPHERIFICATION u1)
(define-constant CATEGORY_GELIFICATION u2)
(define-constant CATEGORY_EMULSIFICATION u3)
(define-constant CATEGORY_TRANSFORMATION u4)
(define-constant CATEGORY_PRESENTATION u5)

;; License types
(define-constant LICENSE_BASIC u1)
(define-constant LICENSE_PREMIUM u2)
(define-constant LICENSE_EXCLUSIVE u3)

;; Royalty rates (in basis points, 100 = 1%)
(define-constant BASIC_ROYALTY_RATE u500) ;; 5%
(define-constant PREMIUM_ROYALTY_RATE u750) ;; 7.5%
(define-constant EXCLUSIVE_ROYALTY_RATE u1000) ;; 10%

;; Data Variables
(define-data-var technique-counter uint u0)
(define-data-var chef-counter uint u0)
(define-data-var restaurant-counter uint u0)
(define-data-var license-counter uint u0)
(define-data-var total-royalties-distributed uint u0)
(define-data-var total-techniques-licensed uint u0)

;; Data Maps
(define-map registered-chefs
  { chef: principal }
  {
    name: (string-ascii 50),
    restaurant: (string-ascii 100),
    specialization: (string-ascii 50),
    techniques-created: uint,
    total-royalties-earned: uint,
    reputation-score: uint, ;; 1-100 scale
    verified: bool,
    registration-date: uint
  }
)

(define-map culinary-techniques
  { technique-id: uint }
  {
    creator: principal,
    name: (string-ascii 100),
    category: uint,
    description: (string-ascii 500),
    ingredients: (list 10 (string-ascii 50)),
    equipment-required: (list 5 (string-ascii 50)),
    difficulty-level: uint, ;; 1-10 scale
    preparation-time: uint, ;; in minutes
    serving-size: uint,
    technique-hash: (string-ascii 64), ;; Cryptographic hash for authenticity
    license-fee: uint,
    royalty-rate: uint, ;; in basis points
    times-licensed: uint,
    active: bool,
    created-at: uint
  }
)

(define-map registered-restaurants
  { restaurant: principal }
  {
    name: (string-ascii 100),
    location: (string-ascii 100),
    cuisine-type: (string-ascii 50),
    head-chef: (string-ascii 50),
    licenses-held: uint,
    total-royalties-paid: uint,
    active-since: uint,
    verified: bool
  }
)

(define-map technique-licenses
  { license-id: uint }
  {
    technique-id: uint,
    licensee: principal, ;; Restaurant or chef
    license-type: uint,
    license-fee-paid: uint,
    royalty-rate: uint,
    start-date: uint,
    expiration-date: uint,
    usage-count: uint,
    total-royalties-paid: uint,
    active: bool
  }
)

(define-map royalty-payments
  { payment-id: uint }
  {
    technique-id: uint,
    license-id: uint,
    payer: principal,
    creator: principal,
    amount: uint,
    usage-date: uint,
    payment-date: uint,
    revenue-reported: uint
  }
)

(define-map technique-authenticity
  { technique-id: uint }
  {
    verified-by: (list 3 principal), ;; Multiple verifiers
    authenticity-score: uint, ;; 1-100 scale
    verification-date: uint,
    evidence-provided: (string-ascii 200),
    community-votes: uint,
    disputed: bool
  }
)

(define-map innovation-adoption
  { technique-id: uint }
  {
    total-adoptions: uint,
    restaurants-using: uint,
    average-rating: uint, ;; 1-100 scale
    success-rate: uint, ;; percentage
    adaptation-variations: uint,
    last-usage-report: uint
  }
)

(define-map chef-collaborations
  { collaboration-id: uint }
  {
    primary-chef: principal,
    collaborating-chefs: (list 5 principal),
    technique-id: uint,
    contribution-percentages: (list 5 uint),
    collaboration-date: uint,
    revenue-sharing-agreed: bool
  }
)

;; Public Functions

;; Register as a chef
(define-public (register-chef (name (string-ascii 50)) (restaurant (string-ascii 100)) (specialization (string-ascii 50)))
  (begin
    (map-set registered-chefs
      { chef: tx-sender }
      {
        name: name,
        restaurant: restaurant,
        specialization: specialization,
        techniques-created: u0,
        total-royalties-earned: u0,
        reputation-score: u50, ;; Starting reputation
        verified: false,
        registration-date: block-height
      }
    )
    (var-set chef-counter (+ (var-get chef-counter) u1))
    (ok true)
  )
)

;; Register a culinary technique
(define-public (register-culinary-technique 
    (name (string-ascii 100)) 
    (category uint) 
    (description (string-ascii 500))
    (ingredients (list 10 (string-ascii 50)))
    (equipment (list 5 (string-ascii 50)))
    (difficulty uint)
    (prep-time uint)
    (serving-size uint)
    (license-fee uint)
    (technique-hash (string-ascii 64))
  )
  (let
    (
      (technique-id (+ (var-get technique-counter) u1))
      (chef-data (unwrap! (map-get? registered-chefs { chef: tx-sender }) ERR_CHEF_NOT_FOUND))
      (royalty-rate (get-royalty-rate-by-category category))
    )
    (asserts! (<= category u5) ERR_INVALID_PARAMETERS)
    (asserts! (and (>= difficulty u1) (<= difficulty u10)) ERR_INVALID_PARAMETERS)
    (asserts! (> license-fee u0) ERR_INVALID_PARAMETERS)
    
    (map-set culinary-techniques
      { technique-id: technique-id }
      {
        creator: tx-sender,
        name: name,
        category: category,
        description: description,
        ingredients: ingredients,
        equipment-required: equipment,
        difficulty-level: difficulty,
        preparation-time: prep-time,
        serving-size: serving-size,
        technique-hash: technique-hash,
        license-fee: license-fee,
        royalty-rate: royalty-rate,
        times-licensed: u0,
        active: true,
        created-at: block-height
      }
    )
    
    ;; Update chef statistics
    (map-set registered-chefs
      { chef: tx-sender }
      (merge chef-data {
        techniques-created: (+ (get techniques-created chef-data) u1)
      })
    )
    
    (var-set technique-counter technique-id)
    (ok technique-id)
  )
)

;; Register restaurant
(define-public (register-restaurant (name (string-ascii 100)) (location (string-ascii 100)) (cuisine-type (string-ascii 50)) (head-chef (string-ascii 50)))
  (begin
    (map-set registered-restaurants
      { restaurant: tx-sender }
      {
        name: name,
        location: location,
        cuisine-type: cuisine-type,
        head-chef: head-chef,
        licenses-held: u0,
        total-royalties-paid: u0,
        active-since: block-height,
        verified: false
      }
    )
    (var-set restaurant-counter (+ (var-get restaurant-counter) u1))
    (ok true)
  )
)

;; License technique to restaurant
(define-public (license-to-restaurant (technique-id uint) (license-type uint) (duration-blocks uint))
  (let
    (
      (license-id (+ (var-get license-counter) u1))
      (technique-data (unwrap! (map-get? culinary-techniques { technique-id: technique-id }) ERR_TECHNIQUE_NOT_FOUND))
      (restaurant-data (unwrap! (map-get? registered-restaurants { restaurant: tx-sender }) ERR_RESTAURANT_NOT_FOUND))
      (license-fee (get license-fee technique-data))
      (royalty-rate (calculate-royalty-rate license-type (get royalty-rate technique-data)))
    )
    (asserts! (get active technique-data) ERR_TECHNIQUE_NOT_FOUND)
    (asserts! (<= license-type LICENSE_EXCLUSIVE) ERR_INVALID_PARAMETERS)
    
    ;; In a real implementation, payment would be handled here
    ;; For now, we assume payment is made off-chain
    
    (map-set technique-licenses
      { license-id: license-id }
      {
        technique-id: technique-id,
        licensee: tx-sender,
        license-type: license-type,
        license-fee-paid: license-fee,
        royalty-rate: royalty-rate,
        start-date: block-height,
        expiration-date: (+ block-height duration-blocks),
        usage-count: u0,
        total-royalties-paid: u0,
        active: true
      }
    )
    
    ;; Update technique statistics
    (map-set culinary-techniques
      { technique-id: technique-id }
      (merge technique-data {
        times-licensed: (+ (get times-licensed technique-data) u1)
      })
    )
    
    ;; Update restaurant statistics
    (map-set registered-restaurants
      { restaurant: tx-sender }
      (merge restaurant-data {
        licenses-held: (+ (get licenses-held restaurant-data) u1)
      })
    )
    
    (var-set license-counter license-id)
    (var-set total-techniques-licensed (+ (var-get total-techniques-licensed) u1))
    (ok license-id)
  )
)

;; Report usage and pay royalties
(define-public (report-usage-and-pay-royalty (license-id uint) (revenue-generated uint))
  (let
    (
      (license-data (unwrap! (map-get? technique-licenses { license-id: license-id }) ERR_LICENSE_NOT_FOUND))
      (technique-data (unwrap! (map-get? culinary-techniques { technique-id: (get technique-id license-data) }) ERR_TECHNIQUE_NOT_FOUND))
      (royalty-amount (/ (* revenue-generated (get royalty-rate license-data)) u10000))
      (creator (get creator technique-data))
    )
    (asserts! (is-eq tx-sender (get licensee license-data)) ERR_UNAUTHORIZED)
    (asserts! (get active license-data) ERR_LICENSE_NOT_FOUND)
    (asserts! (> revenue-generated u0) ERR_INVALID_PARAMETERS)
    
    ;; Update license usage
    (map-set technique-licenses
      { license-id: license-id }
      (merge license-data {
        usage-count: (+ (get usage-count license-data) u1),
        total-royalties-paid: (+ (get total-royalties-paid license-data) royalty-amount)
      })
    )
    
    ;; Distribute royalty to creator
    (unwrap! (distribute-royalty creator royalty-amount technique-data) ERR_INVALID_PARAMETERS)
    
    ;; Record payment
    (map-set royalty-payments
      { payment-id: (+ (var-get license-counter) u1) }
      {
        technique-id: (get technique-id license-data),
        license-id: license-id,
        payer: tx-sender,
        creator: creator,
        amount: royalty-amount,
        usage-date: block-height,
        payment-date: block-height,
        revenue-reported: revenue-generated
      }
    )
    
    (var-set total-royalties-distributed (+ (var-get total-royalties-distributed) royalty-amount))
    (ok royalty-amount)
  )
)

;; Verify technique authenticity
(define-public (verify-technique-authenticity (technique-id uint) (evidence (string-ascii 200)) (authenticity-score uint))
  (let
    (
      (technique-data (unwrap! (map-get? culinary-techniques { technique-id: technique-id }) ERR_TECHNIQUE_NOT_FOUND))
      (verifier-data (unwrap! (map-get? registered-chefs { chef: tx-sender }) ERR_CHEF_NOT_FOUND))
    )
    (asserts! (>= (get reputation-score verifier-data) u70) ERR_UNAUTHORIZED) ;; Only high-reputation chefs can verify
    (asserts! (and (>= authenticity-score u1) (<= authenticity-score u100)) ERR_INVALID_PARAMETERS)
    
    (map-set technique-authenticity
      { technique-id: technique-id }
      {
        verified-by: (list tx-sender),
        authenticity-score: authenticity-score,
        verification-date: block-height,
        evidence-provided: evidence,
        community-votes: u1,
        disputed: false
      }
    )
    
    (ok true)
  )
)

;; Track innovation adoption
(define-public (update-innovation-adoption (technique-id uint) (rating uint) (success bool))
  (let
    (
      (technique-data (unwrap! (map-get? culinary-techniques { technique-id: technique-id }) ERR_TECHNIQUE_NOT_FOUND))
      (current-adoption (default-to 
        {
          total-adoptions: u0,
          restaurants-using: u0,
          average-rating: u0,
          success-rate: u0,
          adaptation-variations: u0,
          last-usage-report: u0
        }
        (map-get? innovation-adoption { technique-id: technique-id })
      ))
    )
    (asserts! (and (>= rating u1) (<= rating u100)) ERR_INVALID_PARAMETERS)
    
    (map-set innovation-adoption
      { technique-id: technique-id }
      (merge current-adoption {
        total-adoptions: (+ (get total-adoptions current-adoption) u1),
        restaurants-using: (+ (get restaurants-using current-adoption) u1),
        average-rating: (/ (+ (* (get average-rating current-adoption) (get total-adoptions current-adoption)) rating) (+ (get total-adoptions current-adoption) u1)),
        success-rate: (if success (+ (get success-rate current-adoption) u1) (get success-rate current-adoption)),
        last-usage-report: block-height
      })
    )
    
    (ok true)
  )
)

;; Read-only functions

(define-read-only (get-chef-info (chef principal))
  (map-get? registered-chefs { chef: chef })
)

(define-read-only (get-technique-details (technique-id uint))
  (map-get? culinary-techniques { technique-id: technique-id })
)

(define-read-only (get-restaurant-info (restaurant principal))
  (map-get? registered-restaurants { restaurant: restaurant })
)

(define-read-only (get-license-details (license-id uint))
  (map-get? technique-licenses { license-id: license-id })
)

(define-read-only (get-technique-authenticity (technique-id uint))
  (map-get? technique-authenticity { technique-id: technique-id })
)

(define-read-only (get-innovation-adoption (technique-id uint))
  (map-get? innovation-adoption { technique-id: technique-id })
)

(define-read-only (get-platform-statistics)
  {
    total-techniques: (var-get technique-counter),
    total-chefs: (var-get chef-counter),
    total-restaurants: (var-get restaurant-counter),
    total-licenses: (var-get license-counter),
    total-royalties-distributed: (var-get total-royalties-distributed),
    techniques-licensed: (var-get total-techniques-licensed)
  }
)

;; Private functions

(define-private (get-royalty-rate-by-category (category uint))
  (if (is-eq category CATEGORY_SPHERIFICATION)
    PREMIUM_ROYALTY_RATE
    (if (is-eq category CATEGORY_GELIFICATION)
      BASIC_ROYALTY_RATE
      (if (is-eq category CATEGORY_EMULSIFICATION)
        PREMIUM_ROYALTY_RATE
        (if (is-eq category CATEGORY_TRANSFORMATION)
          EXCLUSIVE_ROYALTY_RATE
          BASIC_ROYALTY_RATE
        )
      )
    )
  )
)

(define-private (calculate-royalty-rate (license-type uint) (base-rate uint))
  (if (is-eq license-type LICENSE_BASIC)
    base-rate
    (if (is-eq license-type LICENSE_PREMIUM)
      (+ base-rate u250) ;; +2.5%
      (+ base-rate u500) ;; +5% for exclusive
    )
  )
)

(define-private (distribute-royalty (creator principal) (amount uint) (technique-data (tuple (creator principal) (name (string-ascii 100)) (category uint) (description (string-ascii 500)) (ingredients (list 10 (string-ascii 50))) (equipment-required (list 5 (string-ascii 50))) (difficulty-level uint) (preparation-time uint) (serving-size uint) (technique-hash (string-ascii 64)) (license-fee uint) (royalty-rate uint) (times-licensed uint) (active bool) (created-at uint))))
  (let
    (
      (chef-data (unwrap! (map-get? registered-chefs { chef: creator }) ERR_CHEF_NOT_FOUND))
    )
    ;; Update chef earnings
    (map-set registered-chefs
      { chef: creator }
      (merge chef-data {
        total-royalties-earned: (+ (get total-royalties-earned chef-data) amount)
      })
    )
    
    ;; In a real implementation, actual token transfer would happen here
    (ok true)
  )
)
