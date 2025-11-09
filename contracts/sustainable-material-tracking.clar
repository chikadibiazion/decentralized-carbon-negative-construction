;; title: sustainable-material-tracking
;; version: 1.0.0
;; summary: Tracks building materials from origin to construction site with carbon footprint verification
;; description: Manages material registration, carbon credit issuance, construction energy tracking,
;;              lifecycle analysis, and material passport creation for sustainable construction

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-invalid-carbon-value (err u105))

;; Carbon credit multipliers (basis points: 10000 = 1.0x)
(define-constant recycled-material-bonus u15000) ;; 1.5x for recycled materials
(define-constant mass-timber-bonus u12000) ;; 1.2x for mass timber
(define-constant low-emission-bonus u11000) ;; 1.1x for low-emission alternatives
(define-constant base-credit-rate u10000) ;; 1.0x base rate

;; Energy efficiency thresholds (kWh per square meter)
(define-constant excellent-efficiency-threshold u50)
(define-constant good-efficiency-threshold u100)
(define-constant penalty-threshold u200)

;; Data Variables
(define-data-var material-id-nonce uint u0)
(define-data-var project-id-nonce uint u0)
(define-data-var total-carbon-credits-issued uint u0)
(define-data-var total-materials-tracked uint u0)

;; Material Types
(define-constant material-type-recycled u1)
(define-constant material-type-mass-timber u2)
(define-constant material-type-low-emission u3)
(define-constant material-type-standard u4)

;; Data Maps

;; Material registry with origin and carbon data
(define-map materials
  { material-id: uint }
  {
    supplier: principal,
    material-name: (string-ascii 100),
    material-type: uint,
    origin-location: (string-ascii 100),
    extraction-date: uint,
    carbon-footprint: uint, ;; kg CO2 equivalent
    quantity: uint,
    unit: (string-ascii 20),
    verified: bool,
    timestamp: uint
  }
)

;; Construction project tracking
(define-map construction-projects
  { project-id: uint }
  {
    owner: principal,
    project-name: (string-ascii 100),
    location: (string-ascii 100),
    area-sqm: uint,
    start-date: uint,
    end-date: uint,
    total-energy-consumed: uint, ;; kWh
    total-carbon-footprint: uint,
    status: (string-ascii 20),
    carbon-credits-earned: uint
  }
)

;; Project material associations
(define-map project-materials
  { project-id: uint, material-id: uint }
  { quantity-used: uint, installation-date: uint }
)

;; Material passports for lifecycle tracking
(define-map material-passports
  { material-id: uint }
  {
    manufacturing-process: (string-ascii 200),
    certifications: (string-ascii 200),
    expected-lifespan-years: uint,
    recyclability-score: uint, ;; 0-100
    maintenance-schedule: (string-ascii 200),
    end-of-life-plan: (string-ascii 200)
  }
)

;; Carbon credit balances
(define-map carbon-credit-balances
  { owner: principal }
  { balance: uint }
)

;; Authorized verifiers who can validate materials
(define-map authorized-verifiers
  { verifier: principal }
  { authorized: bool, specialty: (string-ascii 50) }
)

;; Public Functions

;; Register a new building material
(define-public (register-material
  (supplier principal)
  (material-name (string-ascii 100))
  (material-type uint)
  (origin-location (string-ascii 100))
  (extraction-date uint)
  (carbon-footprint uint)
  (quantity uint)
  (unit (string-ascii 20)))
  (let
    (
      (new-id (+ (var-get material-id-nonce) u1))
    )
    (asserts! (> quantity u0) err-invalid-amount)
    (asserts! (> carbon-footprint u0) err-invalid-carbon-value)
    
    (map-set materials
      { material-id: new-id }
      {
        supplier: supplier,
        material-name: material-name,
        material-type: material-type,
        origin-location: origin-location,
        extraction-date: extraction-date,
        carbon-footprint: carbon-footprint,
        quantity: quantity,
        unit: unit,
        verified: false,
        timestamp: stacks-block-height
      }
    )
    
    (var-set material-id-nonce new-id)
    (var-set total-materials-tracked (+ (var-get total-materials-tracked) u1))
    (ok new-id)
  )
)

;; Create material passport for detailed lifecycle tracking
(define-public (create-material-passport
  (material-id uint)
  (manufacturing-process (string-ascii 200))
  (certifications (string-ascii 200))
  (expected-lifespan-years uint)
  (recyclability-score uint)
  (maintenance-schedule (string-ascii 200))
  (end-of-life-plan (string-ascii 200)))
  (let
    (
      (material (unwrap! (map-get? materials { material-id: material-id }) err-not-found))
    )
    (asserts! (is-eq (get supplier material) tx-sender) err-unauthorized)
    (asserts! (<= recyclability-score u100) err-invalid-amount)
    
    (map-set material-passports
      { material-id: material-id }
      {
        manufacturing-process: manufacturing-process,
        certifications: certifications,
        expected-lifespan-years: expected-lifespan-years,
        recyclability-score: recyclability-score,
        maintenance-schedule: maintenance-schedule,
        end-of-life-plan: end-of-life-plan
      }
    )
    (ok true)
  )
)

;; Verify material authenticity (only authorized verifiers)
(define-public (verify-material (material-id uint))
  (let
    (
      (material (unwrap! (map-get? materials { material-id: material-id }) err-not-found))
      (verifier-info (unwrap! (map-get? authorized-verifiers { verifier: tx-sender }) err-unauthorized))
    )
    (asserts! (get authorized verifier-info) err-unauthorized)
    
    (map-set materials
      { material-id: material-id }
      (merge material { verified: true })
    )
    (ok true)
  )
)

;; Register construction project
(define-public (register-project
  (project-name (string-ascii 100))
  (location (string-ascii 100))
  (area-sqm uint)
  (start-date uint))
  (let
    (
      (new-id (+ (var-get project-id-nonce) u1))
    )
    (asserts! (> area-sqm u0) err-invalid-amount)
    
    (map-set construction-projects
      { project-id: new-id }
      {
        owner: tx-sender,
        project-name: project-name,
        location: location,
        area-sqm: area-sqm,
        start-date: start-date,
        end-date: u0,
        total-energy-consumed: u0,
        total-carbon-footprint: u0,
        status: "active",
        carbon-credits-earned: u0
      }
    )
    
    (var-set project-id-nonce new-id)
    (ok new-id)
  )
)

;; Add material to project
(define-public (add-material-to-project
  (project-id uint)
  (material-id uint)
  (quantity-used uint))
  (let
    (
      (project (unwrap! (map-get? construction-projects { project-id: project-id }) err-not-found))
      (material (unwrap! (map-get? materials { material-id: material-id }) err-not-found))
    )
    (asserts! (is-eq (get owner project) tx-sender) err-unauthorized)
    (asserts! (get verified material) err-unauthorized)
    (asserts! (> quantity-used u0) err-invalid-amount)
    
    (map-set project-materials
      { project-id: project-id, material-id: material-id }
      { quantity-used: quantity-used, installation-date: stacks-block-height }
    )
    
    ;; Update project carbon footprint
    (let
      (
        (material-carbon (* (get carbon-footprint material) quantity-used))
        (new-total (+ (get total-carbon-footprint project) material-carbon))
      )
      (map-set construction-projects
        { project-id: project-id }
        (merge project { total-carbon-footprint: new-total })
      )
    )
    (ok true)
  )
)

;; Record energy consumption during construction
(define-public (record-energy-consumption
  (project-id uint)
  (energy-kwh uint))
  (let
    (
      (project (unwrap! (map-get? construction-projects { project-id: project-id }) err-not-found))
    )
    (asserts! (is-eq (get owner project) tx-sender) err-unauthorized)
    (asserts! (> energy-kwh u0) err-invalid-amount)
    
    (map-set construction-projects
      { project-id: project-id }
      (merge project { total-energy-consumed: (+ (get total-energy-consumed project) energy-kwh) })
    )
    (ok true)
  )
)

;; Calculate and issue carbon credits based on material choices and efficiency
(define-public (issue-carbon-credits (project-id uint) (material-id uint))
  (let
    (
      (project (unwrap! (map-get? construction-projects { project-id: project-id }) err-not-found))
      (material (unwrap! (map-get? materials { material-id: material-id }) err-not-found))
      (project-material (unwrap! (map-get? project-materials { project-id: project-id, material-id: material-id }) err-not-found))
      (material-type (get material-type material))
      (bonus-multiplier (if (is-eq material-type material-type-recycled)
                           recycled-material-bonus
                           (if (is-eq material-type material-type-mass-timber)
                              mass-timber-bonus
                              (if (is-eq material-type material-type-low-emission)
                                 low-emission-bonus
                                 base-credit-rate))))
      (base-credits (/ (get carbon-footprint material) u100))
      (credits-earned (/ (* base-credits bonus-multiplier) u10000))
      (current-balance (default-to { balance: u0 } (map-get? carbon-credit-balances { owner: (get owner project) })))
    )
    (asserts! (is-eq (get owner project) tx-sender) err-unauthorized)
    (asserts! (get verified material) err-unauthorized)
    
    ;; Update credit balance
    (map-set carbon-credit-balances
      { owner: tx-sender }
      { balance: (+ (get balance current-balance) credits-earned) }
    )
    
    ;; Update project credits
    (map-set construction-projects
      { project-id: project-id }
      (merge project { carbon-credits-earned: (+ (get carbon-credits-earned project) credits-earned) })
    )
    
    (var-set total-carbon-credits-issued (+ (var-get total-carbon-credits-issued) credits-earned))
    (ok credits-earned)
  )
)

;; Complete project and finalize metrics
(define-public (complete-project (project-id uint) (end-date uint))
  (let
    (
      (project (unwrap! (map-get? construction-projects { project-id: project-id }) err-not-found))
    )
    (asserts! (is-eq (get owner project) tx-sender) err-unauthorized)
    
    (map-set construction-projects
      { project-id: project-id }
      (merge project { end-date: end-date, status: "completed" })
    )
    (ok true)
  )
)

;; Authorize verifier (contract owner only)
(define-public (authorize-verifier (verifier principal) (specialty (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-verifiers
      { verifier: verifier }
      { authorized: true, specialty: specialty }
    )
    (ok true)
  )
)

;; Read-only Functions

(define-read-only (get-material (material-id uint))
  (map-get? materials { material-id: material-id })
)

(define-read-only (get-project (project-id uint))
  (map-get? construction-projects { project-id: project-id })
)

(define-read-only (get-material-passport (material-id uint))
  (map-get? material-passports { material-id: material-id })
)

(define-read-only (get-carbon-credit-balance (owner principal))
  (default-to { balance: u0 } (map-get? carbon-credit-balances { owner: owner }))
)

(define-read-only (get-project-material (project-id uint) (material-id uint))
  (map-get? project-materials { project-id: project-id, material-id: material-id })
)

(define-read-only (get-total-carbon-credits-issued)
  (ok (var-get total-carbon-credits-issued))
)

(define-read-only (get-total-materials-tracked)
  (ok (var-get total-materials-tracked))
)

(define-read-only (calculate-energy-efficiency (project-id uint))
  (let
    (
      (project (unwrap! (map-get? construction-projects { project-id: project-id }) err-not-found))
      (energy-per-sqm (/ (get total-energy-consumed project) (get area-sqm project)))
    )
    (ok energy-per-sqm)
  )
)

(define-read-only (is-verifier-authorized (verifier principal))
  (match (map-get? authorized-verifiers { verifier: verifier })
    verifier-info (ok (get authorized verifier-info))
    (ok false)
  )
)

