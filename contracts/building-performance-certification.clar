;; title: building-performance-certification
;; version: 1.0.0
;; summary: Monitors building energy performance and issues certifications with incentives
;; description: Integrates IoT sensor data, certifies green building standards, distributes
;;              performance-based incentives, maintains carbon-negative registry, and enables
;;              carbon offset monetization for exceptional sustainability performance

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-invalid-value (err u203))
(define-constant err-unauthorized (err u204))
(define-constant err-not-certified (err u205))
(define-constant err-below-threshold (err u206))

;; Certification Standards
(define-constant cert-leed-platinum u1)
(define-constant cert-leed-gold u2)
(define-constant cert-leed-silver u3)
(define-constant cert-passive-house u4)
(define-constant cert-breeam-outstanding u5)
(define-constant cert-breeam-excellent u6)

;; Performance thresholds (kWh per square meter per year)
(define-constant carbon-negative-threshold u20) ;; Extremely efficient
(define-constant exceptional-threshold u50)
(define-constant good-threshold u100)
(define-constant standard-threshold u150)

;; Incentive multipliers (basis points: 10000 = 1.0x)
(define-constant carbon-negative-bonus u30000) ;; 3.0x for carbon-negative buildings
(define-constant exceptional-bonus u20000) ;; 2.0x for exceptional performance
(define-constant good-bonus u15000) ;; 1.5x for good performance
(define-constant standard-bonus u10000) ;; 1.0x for meeting standards

;; Tax credit rates (basis points)
(define-constant max-tax-credit-rate u2500) ;; 25% max tax credit

;; Data Variables
(define-data-var building-id-nonce uint u0)
(define-data-var sensor-reading-nonce uint u0)
(define-data-var total-incentives-distributed uint u0)
(define-data-var total-carbon-offsets-generated uint u0)
(define-data-var carbon-negative-building-count uint u0)

;; Data Maps

;; Building registry
(define-map buildings
  { building-id: uint }
  {
    owner: principal,
    building-name: (string-ascii 100),
    location: (string-ascii 100),
    area-sqm: uint,
    construction-year: uint,
    building-type: (string-ascii 50),
    registered-date: uint,
    is-carbon-negative: bool
  }
)

;; IoT sensor integration
(define-map iot-sensors
  { sensor-id: (string-ascii 50) }
  {
    building-id: uint,
    sensor-type: (string-ascii 50), ;; electricity, gas, water, solar, etc.
    installation-date: uint,
    active: bool,
    last-reading-timestamp: uint
  }
)

;; Energy consumption readings
(define-map energy-readings
  { reading-id: uint }
  {
    building-id: uint,
    sensor-id: (string-ascii 50),
    consumption-kwh: uint,
    timestamp: uint,
    reading-period-days: uint
  }
)

;; Building certifications
(define-map building-certifications
  { building-id: uint, cert-type: uint }
  {
    certification-date: uint,
    expiry-date: uint,
    certifying-body: principal,
    score: uint, ;; 0-100
    verified: bool
  }
)

;; Performance-based incentives
(define-map performance-incentives
  { building-id: uint, period: uint }
  {
    start-date: uint,
    end-date: uint,
    avg-energy-consumption: uint,
    performance-score: uint,
    incentive-amount: uint,
    tax-credit-amount: uint,
    claimed: bool
  }
)

;; Carbon offset credits
(define-map carbon-offset-balances
  { building-id: uint }
  {
    total-offsets-generated: uint,
    offsets-sold: uint,
    offsets-available: uint,
    revenue-earned: uint
  }
)

;; Carbon-negative building registry
(define-map carbon-negative-registry
  { building-id: uint }
  {
    certification-date: uint,
    annual-energy-savings: uint,
    carbon-offset-rate: uint, ;; kg CO2 per year
    renewable-energy-pct: uint, ;; percentage
    featured: bool
  }
)

;; Authorized certifying bodies
(define-map authorized-certifiers
  { certifier: principal }
  {
    authorized: bool,
    certification-types: (list 10 uint),
    certifications-issued: uint
  }
)

;; Building performance analytics
(define-map performance-analytics
  { building-id: uint }
  {
    total-readings: uint,
    avg-daily-consumption: uint,
    peak-consumption: uint,
    lowest-consumption: uint,
    efficiency-trend: int, ;; positive = improving, negative = declining
    last-updated: uint
  }
)

;; Public Functions

;; Register a building for performance monitoring
(define-public (register-building
  (building-name (string-ascii 100))
  (location (string-ascii 100))
  (area-sqm uint)
  (construction-year uint)
  (building-type (string-ascii 50)))
  (let
    (
      (new-id (+ (var-get building-id-nonce) u1))
    )
    (asserts! (> area-sqm u0) err-invalid-value)
    
    (map-set buildings
      { building-id: new-id }
      {
        owner: tx-sender,
        building-name: building-name,
        location: location,
        area-sqm: area-sqm,
        construction-year: construction-year,
        building-type: building-type,
        registered-date: stacks-block-height,
        is-carbon-negative: false
      }
    )
    
    (var-set building-id-nonce new-id)
    (ok new-id)
  )
)

;; Register IoT sensor for a building
(define-public (register-iot-sensor
  (building-id uint)
  (sensor-id (string-ascii 50))
  (sensor-type (string-ascii 50)))
  (let
    (
      (building (unwrap! (map-get? buildings { building-id: building-id }) err-not-found))
    )
    (asserts! (is-eq (get owner building) tx-sender) err-unauthorized)
    
    (map-set iot-sensors
      { sensor-id: sensor-id }
      {
        building-id: building-id,
        sensor-type: sensor-type,
        installation-date: stacks-block-height,
        active: true,
        last-reading-timestamp: u0
      }
    )
    (ok true)
  )
)

;; Submit energy consumption reading from IoT sensor
(define-public (submit-energy-reading
  (building-id uint)
  (sensor-id (string-ascii 50))
  (consumption-kwh uint)
  (reading-period-days uint))
  (let
    (
      (building (unwrap! (map-get? buildings { building-id: building-id }) err-not-found))
      (sensor (unwrap! (map-get? iot-sensors { sensor-id: sensor-id }) err-not-found))
      (new-reading-id (+ (var-get sensor-reading-nonce) u1))
    )
    (asserts! (get active sensor) err-unauthorized)
    (asserts! (is-eq (get building-id sensor) building-id) err-unauthorized)
    (asserts! (> consumption-kwh u0) err-invalid-value)
    
    ;; Record the reading
    (map-set energy-readings
      { reading-id: new-reading-id }
      {
        building-id: building-id,
        sensor-id: sensor-id,
        consumption-kwh: consumption-kwh,
        timestamp: stacks-block-height,
        reading-period-days: reading-period-days
      }
    )
    
    ;; Update sensor last reading
    (map-set iot-sensors
      { sensor-id: sensor-id }
      (merge sensor { last-reading-timestamp: stacks-block-height })
    )
    
    (var-set sensor-reading-nonce new-reading-id)
    (ok new-reading-id)
  )
)

;; Issue green building certification
(define-public (issue-certification
  (building-id uint)
  (cert-type uint)
  (score uint)
  (expiry-date uint))
  (let
    (
      (building (unwrap! (map-get? buildings { building-id: building-id }) err-not-found))
      (certifier-info (unwrap! (map-get? authorized-certifiers { certifier: tx-sender }) err-unauthorized))
    )
    (asserts! (get authorized certifier-info) err-unauthorized)
    (asserts! (<= score u100) err-invalid-value)
    
    (map-set building-certifications
      { building-id: building-id, cert-type: cert-type }
      {
        certification-date: stacks-block-height,
        expiry-date: expiry-date,
        certifying-body: tx-sender,
        score: score,
        verified: true
      }
    )
    
    ;; Update certifier stats
    (map-set authorized-certifiers
      { certifier: tx-sender }
      (merge certifier-info { certifications-issued: (+ (get certifications-issued certifier-info) u1) })
    )
    
    (ok true)
  )
)

;; Calculate and distribute performance-based incentive
(define-public (calculate-performance-incentive
  (building-id uint)
  (period uint)
  (start-date uint)
  (end-date uint)
  (avg-consumption uint))
  (let
    (
      (building (unwrap! (map-get? buildings { building-id: building-id }) err-not-found))
      (energy-per-sqm (/ avg-consumption (get area-sqm building)))
      (performance-multiplier (if (<= energy-per-sqm carbon-negative-threshold)
                                 carbon-negative-bonus
                                 (if (<= energy-per-sqm exceptional-threshold)
                                    exceptional-bonus
                                    (if (<= energy-per-sqm good-threshold)
                                       good-bonus
                                       standard-bonus))))
      (base-incentive u1000000) ;; Base 1M tokens
      (incentive-amount (/ (* base-incentive performance-multiplier) u10000))
      (tax-credit-pct (if (<= energy-per-sqm carbon-negative-threshold)
                         max-tax-credit-rate
                         (/ (* max-tax-credit-rate u10000) performance-multiplier)))
      (tax-credit-amount (/ (* incentive-amount tax-credit-pct) u10000))
      (performance-score (if (<= energy-per-sqm carbon-negative-threshold)
                           u100
                           (/ (* u100 standard-threshold) energy-per-sqm)))
    )
    (asserts! (is-eq (get owner building) tx-sender) err-unauthorized)
    (asserts! (>= performance-score u60) err-below-threshold) ;; Minimum 60% performance required
    
    (map-set performance-incentives
      { building-id: building-id, period: period }
      {
        start-date: start-date,
        end-date: end-date,
        avg-energy-consumption: avg-consumption,
        performance-score: performance-score,
        incentive-amount: incentive-amount,
        tax-credit-amount: tax-credit-amount,
        claimed: false
      }
    )
    
    (var-set total-incentives-distributed (+ (var-get total-incentives-distributed) incentive-amount))
    (ok incentive-amount)
  )
)

;; Claim performance incentive
(define-public (claim-incentive (building-id uint) (period uint))
  (let
    (
      (building (unwrap! (map-get? buildings { building-id: building-id }) err-not-found))
      (incentive (unwrap! (map-get? performance-incentives { building-id: building-id, period: period }) err-not-found))
    )
    (asserts! (is-eq (get owner building) tx-sender) err-unauthorized)
    (asserts! (not (get claimed incentive)) err-already-exists)
    
    (map-set performance-incentives
      { building-id: building-id, period: period }
      (merge incentive { claimed: true })
    )
    
    (ok (get incentive-amount incentive))
  )
)

;; Register building as carbon-negative
(define-public (register-carbon-negative
  (building-id uint)
  (annual-energy-savings uint)
  (carbon-offset-rate uint)
  (renewable-energy-pct uint))
  (let
    (
      (building (unwrap! (map-get? buildings { building-id: building-id }) err-not-found))
    )
    (asserts! (is-eq (get owner building) tx-sender) err-unauthorized)
    (asserts! (<= renewable-energy-pct u100) err-invalid-value)
    
    ;; Update building status
    (map-set buildings
      { building-id: building-id }
      (merge building { is-carbon-negative: true })
    )
    
    ;; Add to carbon-negative registry
    (map-set carbon-negative-registry
      { building-id: building-id }
      {
        certification-date: stacks-block-height,
        annual-energy-savings: annual-energy-savings,
        carbon-offset-rate: carbon-offset-rate,
        renewable-energy-pct: renewable-energy-pct,
        featured: false
      }
    )
    
    (var-set carbon-negative-building-count (+ (var-get carbon-negative-building-count) u1))
    (ok true)
  )
)

;; Generate carbon offset credits for exceptional performance
(define-public (generate-carbon-offsets
  (building-id uint)
  (offset-amount uint))
  (let
    (
      (building (unwrap! (map-get? buildings { building-id: building-id }) err-not-found))
      (registry-entry (unwrap! (map-get? carbon-negative-registry { building-id: building-id }) err-not-found))
      (current-balance (default-to
                        { total-offsets-generated: u0, offsets-sold: u0, offsets-available: u0, revenue-earned: u0 }
                        (map-get? carbon-offset-balances { building-id: building-id })))
    )
    (asserts! (is-eq (get owner building) tx-sender) err-unauthorized)
    (asserts! (get is-carbon-negative building) err-not-certified)
    (asserts! (> offset-amount u0) err-invalid-value)
    
    (map-set carbon-offset-balances
      { building-id: building-id }
      {
        total-offsets-generated: (+ (get total-offsets-generated current-balance) offset-amount),
        offsets-sold: (get offsets-sold current-balance),
        offsets-available: (+ (get offsets-available current-balance) offset-amount),
        revenue-earned: (get revenue-earned current-balance)
      }
    )
    
    (var-set total-carbon-offsets-generated (+ (var-get total-carbon-offsets-generated) offset-amount))
    (ok true)
  )
)

;; Sell carbon offset credits
(define-public (sell-carbon-offsets
  (building-id uint)
  (offset-amount uint)
  (price-per-offset uint))
  (let
    (
      (building (unwrap! (map-get? buildings { building-id: building-id }) err-not-found))
      (balance (unwrap! (map-get? carbon-offset-balances { building-id: building-id }) err-not-found))
      (revenue (* offset-amount price-per-offset))
    )
    (asserts! (is-eq (get owner building) tx-sender) err-unauthorized)
    (asserts! (<= offset-amount (get offsets-available balance)) err-invalid-value)
    
    (map-set carbon-offset-balances
      { building-id: building-id }
      {
        total-offsets-generated: (get total-offsets-generated balance),
        offsets-sold: (+ (get offsets-sold balance) offset-amount),
        offsets-available: (- (get offsets-available balance) offset-amount),
        revenue-earned: (+ (get revenue-earned balance) revenue)
      }
    )
    
    (ok revenue)
  )
)

;; Update performance analytics
(define-public (update-performance-analytics
  (building-id uint)
  (avg-daily uint)
  (peak uint)
  (lowest uint)
  (trend int))
  (let
    (
      (building (unwrap! (map-get? buildings { building-id: building-id }) err-not-found))
      (current-analytics (default-to
                          { total-readings: u0, avg-daily-consumption: u0, peak-consumption: u0,
                            lowest-consumption: u0, efficiency-trend: 0, last-updated: u0 }
                          (map-get? performance-analytics { building-id: building-id })))
    )
    (asserts! (is-eq (get owner building) tx-sender) err-unauthorized)
    
    (map-set performance-analytics
      { building-id: building-id }
      {
        total-readings: (+ (get total-readings current-analytics) u1),
        avg-daily-consumption: avg-daily,
        peak-consumption: peak,
        lowest-consumption: lowest,
        efficiency-trend: trend,
        last-updated: stacks-block-height
      }
    )
    (ok true)
  )
)

;; Authorize certifying body (contract owner only)
(define-public (authorize-certifier
  (certifier principal)
  (cert-types (list 10 uint)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-certifiers
      { certifier: certifier }
      {
        authorized: true,
        certification-types: cert-types,
        certifications-issued: u0
      }
    )
    (ok true)
  )
)

;; Read-only Functions

(define-read-only (get-building (building-id uint))
  (map-get? buildings { building-id: building-id })
)

(define-read-only (get-sensor (sensor-id (string-ascii 50)))
  (map-get? iot-sensors { sensor-id: sensor-id })
)

(define-read-only (get-energy-reading (reading-id uint))
  (map-get? energy-readings { reading-id: reading-id })
)

(define-read-only (get-certification (building-id uint) (cert-type uint))
  (map-get? building-certifications { building-id: building-id, cert-type: cert-type })
)

(define-read-only (get-performance-incentive (building-id uint) (period uint))
  (map-get? performance-incentives { building-id: building-id, period: period })
)

(define-read-only (get-carbon-offset-balance (building-id uint))
  (map-get? carbon-offset-balances { building-id: building-id })
)

(define-read-only (get-carbon-negative-status (building-id uint))
  (map-get? carbon-negative-registry { building-id: building-id })
)

(define-read-only (get-performance-analytics (building-id uint))
  (map-get? performance-analytics { building-id: building-id })
)

(define-read-only (get-total-incentives-distributed)
  (ok (var-get total-incentives-distributed))
)

(define-read-only (get-total-carbon-offsets)
  (ok (var-get total-carbon-offsets-generated))
)

(define-read-only (get-carbon-negative-count)
  (ok (var-get carbon-negative-building-count))
)

(define-read-only (is-certifier-authorized (certifier principal))
  (match (map-get? authorized-certifiers { certifier: certifier })
    certifier-info (ok (get authorized certifier-info))
    (ok false)
  )
)

