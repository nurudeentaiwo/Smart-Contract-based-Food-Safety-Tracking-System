;; Smart Contract-based Food Safety Tracking System
;; Tracks food products from farm to table with safety checkpoints

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u400))
(define-constant err-not-found (err u401))
(define-constant err-unauthorized (err u402))
(define-constant err-already-exists (err u403))
(define-constant err-invalid-status (err u404))
(define-constant err-expired-product (err u405))
(define-constant err-failed-inspection (err u406))
(define-constant err-invalid-temperature (err u407))
(define-constant err-recall-active (err u408))
(define-constant err-invalid-participant (err u409))

;; Data Variables
(define-data-var product-counter uint u0)
(define-data-var batch-counter uint u0)
(define-data-var inspection-counter uint u0)
(define-data-var recall-counter uint u0)

;; Product Categories
;; 1 = Produce (fruits, vegetables)
;; 2 = Meat & Poultry
;; 3 = Dairy
;; 4 = Seafood
;; 5 = Processed Foods
;; 6 = Beverages

;; Supply Chain Stages
;; 1 = Farm/Origin
;; 2 = Processing
;; 3 = Storage
;; 4 = Transportation
;; 5 = Distribution
;; 6 = Retail
;; 7 = Consumer

;; Product Registry
(define-map products
    { product-id: uint }
    {
        name: (string-ascii 200),
        category: uint,
        producer: principal,
        batch-id: uint,
        production-date: uint,
        expiry-date: uint,
        origin-location: (string-ascii 100),
        certifications: (string-ascii 200),
        current-stage: uint,
        current-handler: principal,
        is-recalled: bool,
        quality-score: uint
    }
)

;; Batch Information
(define-map batches
    { batch-id: uint }
    {
        batch-number: (string-ascii 50),
        producer: principal,
        production-date: uint,
        total-units: uint,
        product-type: (string-ascii 100),
        farm-location: (string-ascii 100),
        harvest-date: uint,
        is-organic: bool
    }
)

;; Supply Chain Participants
(define-map participants
    { participant: principal }
    {
        name: (string-ascii 200),
        role: (string-ascii 50),
        license-number: (string-ascii 100),
        registration-date: uint,
        is-verified: bool,
        certification-level: uint
    }
)

;; Product Journey - Track movement through supply chain
(define-map product-journey
    { product-id: uint, checkpoint-id: uint }
    {
        stage: uint,
        handler: principal,
        location: (string-ascii 100),
        timestamp: uint,
        temperature: (optional int),
        humidity: (optional uint),
        notes: (string-ascii 500)
    }
)

;; Track checkpoint count per product
(define-map checkpoint-count
    { product-id: uint }
    { count: uint }
)

;; Quality Inspections
(define-map inspections
    { inspection-id: uint }
    {
        product-id: uint,
        inspector: principal,
        inspection-date: uint,
        inspection-type: (string-ascii 50),
        passed: bool,
        score: uint,
        findings: (string-ascii 500),
        corrective-actions: (string-ascii 500)
    }
)

;; Temperature Logs - Critical for food safety
(define-map temperature-logs
    { product-id: uint, log-id: uint }
    {
        temperature: int,
        timestamp: uint,
        recorded-by: principal,
        location: (string-ascii 100),
        within-range: bool
    }
)

;; Track temperature log count per product
(define-map temp-log-count
    { product-id: uint }
    { count: uint }
)

;; Recalls
(define-map recalls
    { recall-id: uint }
    {
        batch-id: uint,
        initiated-by: principal,
        reason: (string-ascii 500),
        severity: uint,
        recall-date: uint,
        affected-products: uint,
        is-active: bool
    }
)

;; Certifications
(define-map product-certifications
    { product-id: uint, cert-type: (string-ascii 50) }
    {
        issued-by: principal,
        issue-date: uint,
        expiry-date: uint,
        cert-number: (string-ascii 100),
        is-valid: bool
    }
)

;; Consumer Reports - Track issues from consumers
(define-map consumer-reports
    { product-id: uint, report-id: uint }
    {
        reporter: principal,
        report-date: uint,
        issue-type: (string-ascii 100),
        description: (string-ascii 500),
        severity: uint,
        resolved: bool
    }
)

;; Track consumer report count per product
(define-map report-count
    { product-id: uint }
    { count: uint }
)

;; Allergen Information
(define-map allergen-info
    { product-id: uint }
    {
        contains-gluten: bool,
        contains-dairy: bool,
        contains-nuts: bool,
        contains-soy: bool,
        contains-eggs: bool,
        other-allergens: (string-ascii 200)
    }
)

;; Read-only functions

(define-read-only (get-product (product-id uint))
    (map-get? products { product-id: product-id })
)

(define-read-only (get-batch (batch-id uint))
    (map-get? batches { batch-id: batch-id })
)

(define-read-only (get-participant (participant principal))
    (map-get? participants { participant: participant })
)

(define-read-only (get-checkpoint (product-id uint) (checkpoint-id uint))
    (map-get? product-journey { product-id: product-id, checkpoint-id: checkpoint-id })
)

(define-read-only (get-checkpoint-count (product-id uint))
    (default-to { count: u0 }
        (map-get? checkpoint-count { product-id: product-id }))
)

(define-read-only (get-inspection (inspection-id uint))
    (map-get? inspections { inspection-id: inspection-id })
)

(define-read-only (get-recall (recall-id uint))
    (map-get? recalls { recall-id: recall-id })
)

(define-read-only (get-temperature-log (product-id uint) (log-id uint))
    (map-get? temperature-logs { product-id: product-id, log-id: log-id })
)

(define-read-only (get-allergen-info (product-id uint))
    (map-get? allergen-info { product-id: product-id })
)

(define-read-only (is-product-safe (product-id uint) (current-timestamp uint))
    (match (get-product product-id)
        product-data
            (ok (and
                (not (get is-recalled product-data))
                (<= current-timestamp (get expiry-date product-data))
                (>= (get quality-score product-data) u70)))
        err-not-found
    )
)

(define-read-only (is-participant-verified (participant principal))
    (default-to false
        (get is-verified (map-get? participants { participant: participant })))
)

(define-read-only (get-product-age (product-id uint) (current-timestamp uint))
    (match (get-product product-id)
        product-data
            (ok (- current-timestamp (get production-date product-data)))
        err-not-found
    )
)

;; Private functions

(define-private (is-temperature-safe (temperature int) (category uint))
    ;; Category-specific temperature ranges (in Celsius * 10 for precision)
    ;; 1 = Produce: 0-10C (0-100)
    ;; 2 = Meat: -2-4C (-20-40)
    ;; 3 = Dairy: 0-7C (0-70)
    ;; 4 = Seafood: -2-2C (-20-20)
    ;; 5 = Processed: varies, assume 0-25C (0-250)
    ;; 6 = Beverages: 0-25C (0-250)
    (if (is-eq category u1)
        (and (>= temperature 0) (<= temperature 100))
        (if (is-eq category u2)
            (and (>= temperature -20) (<= temperature 40))
            (if (is-eq category u3)
                (and (>= temperature 0) (<= temperature 70))
                (if (is-eq category u4)
                    (and (>= temperature -20) (<= temperature 20))
                    (and (>= temperature 0) (<= temperature 250))))))
)

;; Public functions

;; Register a supply chain participant
(define-public (register-participant
    (name (string-ascii 200))
    (role (string-ascii 50))
    (license-number (string-ascii 100))
    (current-timestamp uint)
    (certification-level uint))
    (begin
        (map-set participants
            { participant: tx-sender }
            {
                name: name,
                role: role,
                license-number: license-number,
                registration-date: current-timestamp,
                is-verified: false,
                certification-level: certification-level
            }
        )
        (ok true)
    )
)

;; Verify a participant (admin only)
(define-public (verify-participant (participant principal))
    (let
        (
            (participant-data (unwrap! (get-participant participant) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (map-set participants
            { participant: participant }
            (merge participant-data { is-verified: true })
        )
        
        (ok true)
    )
)

;; Create a new batch
(define-public (create-batch
    (batch-number (string-ascii 50))
    (production-date uint)
    (total-units uint)
    (product-type (string-ascii 100))
    (farm-location (string-ascii 100))
    (harvest-date uint)
    (is-organic bool))
    (let
        (
            (new-batch-id (+ (var-get batch-counter) u1))
        )
        (asserts! (is-participant-verified tx-sender) err-invalid-participant)
        
        (map-set batches
            { batch-id: new-batch-id }
            {
                batch-number: batch-number,
                producer: tx-sender,
                production-date: production-date,
                total-units: total-units,
                product-type: product-type,
                farm-location: farm-location,
                harvest-date: harvest-date,
                is-organic: is-organic
            }
        )
        
        (var-set batch-counter new-batch-id)
        (ok new-batch-id)
    )
)

;; Register a new product
(define-public (register-product
    (name (string-ascii 200))
    (category uint)
    (batch-id uint)
    (production-date uint)
    (expiry-date uint)
    (origin-location (string-ascii 100))
    (certifications (string-ascii 200)))
    (let
        (
            (new-product-id (+ (var-get product-counter) u1))
            (batch-data (unwrap! (get-batch batch-id) err-not-found))
        )
        (asserts! (is-participant-verified tx-sender) err-invalid-participant)
        (asserts! (> expiry-date production-date) err-invalid-status)
        
        (map-set products
            { product-id: new-product-id }
            {
                name: name,
                category: category,
                producer: tx-sender,
                batch-id: batch-id,
                production-date: production-date,
                expiry-date: expiry-date,
                origin-location: origin-location,
                certifications: certifications,
                current-stage: u1,
                current-handler: tx-sender,
                is-recalled: false,
                quality-score: u100
            }
        )
        
        ;; Initialize checkpoint count
        (map-set checkpoint-count
            { product-id: new-product-id }
            { count: u0 }
        )
        
        ;; Initialize temperature log count
        (map-set temp-log-count
            { product-id: new-product-id }
            { count: u0 }
        )
        
        ;; Initialize report count
        (map-set report-count
            { product-id: new-product-id }
            { count: u0 }
        )
        
        (var-set product-counter new-product-id)
        (ok new-product-id)
    )
)

;; Add checkpoint to product journey
(define-public (add-checkpoint
    (product-id uint)
    (stage uint)
    (location (string-ascii 100))
    (timestamp uint)
    (temperature (optional int))
    (humidity (optional uint))
    (notes (string-ascii 500)))
    (let
        (
            (product-data (unwrap! (get-product product-id) err-not-found))
            (current-count (get count (get-checkpoint-count product-id)))
            (new-checkpoint-id (+ current-count u1))
        )
        (asserts! (is-participant-verified tx-sender) err-invalid-participant)
        (asserts! (not (get is-recalled product-data)) err-recall-active)
        
        (map-set product-journey
            { product-id: product-id, checkpoint-id: new-checkpoint-id }
            {
                stage: stage,
                handler: tx-sender,
                location: location,
                timestamp: timestamp,
                temperature: temperature,
                humidity: humidity,
                notes: notes
            }
        )
        
        (map-set checkpoint-count
            { product-id: product-id }
            { count: new-checkpoint-id }
        )
        
        ;; Update product current stage and handler
        (map-set products
            { product-id: product-id }
            (merge product-data {
                current-stage: stage,
                current-handler: tx-sender
            })
        )
        
        (ok new-checkpoint-id)
    )
)

;; Log temperature reading
(define-public (log-temperature
    (product-id uint)
    (temperature int)
    (timestamp uint)
    (location (string-ascii 100)))
    (let
        (
            (product-data (unwrap! (get-product product-id) err-not-found))
            (current-count (get count (default-to { count: u0 } 
                (map-get? temp-log-count { product-id: product-id }))))
            (new-log-id (+ current-count u1))
            (is-safe (is-temperature-safe temperature (get category product-data)))
        )
        (asserts! (is-participant-verified tx-sender) err-invalid-participant)
        
        (map-set temperature-logs
            { product-id: product-id, log-id: new-log-id }
            {
                temperature: temperature,
                timestamp: timestamp,
                recorded-by: tx-sender,
                location: location,
                within-range: is-safe
            }
        )
        
        (map-set temp-log-count
            { product-id: product-id }
            { count: new-log-id }
        )
        
        ;; Update quality score if temperature is unsafe
        (if (not is-safe)
            (map-set products
                { product-id: product-id }
                (merge product-data {
                    quality-score: (if (>= (get quality-score product-data) u10)
                        (- (get quality-score product-data) u10)
                        u0)
                }))
            true)
        
        (ok new-log-id)
    )
)

;; Conduct quality inspection
(define-public (conduct-inspection
    (product-id uint)
    (inspection-date uint)
    (inspection-type (string-ascii 50))
    (passed bool)
    (score uint)
    (findings (string-ascii 500))
    (corrective-actions (string-ascii 500)))
    (let
        (
            (product-data (unwrap! (get-product product-id) err-not-found))
            (new-inspection-id (+ (var-get inspection-counter) u1))
        )
        (asserts! (is-participant-verified tx-sender) err-invalid-participant)
        
        (map-set inspections
            { inspection-id: new-inspection-id }
            {
                product-id: product-id,
                inspector: tx-sender,
                inspection-date: inspection-date,
                inspection-type: inspection-type,
                passed: passed,
                score: score,
                findings: findings,
                corrective-actions: corrective-actions
            }
        )
        
        ;; Update product quality score
        (map-set products
            { product-id: product-id }
            (merge product-data { quality-score: score })
        )
        
        (var-set inspection-counter new-inspection-id)
        (ok new-inspection-id)
    )
)

;; Initiate product recall
(define-public (initiate-recall
    (batch-id uint)
    (reason (string-ascii 500))
    (severity uint)
    (recall-date uint)
    (affected-products uint))
    (let
        (
            (batch-data (unwrap! (get-batch batch-id) err-not-found))
            (new-recall-id (+ (var-get recall-counter) u1))
        )
        (asserts! (or 
            (is-eq tx-sender contract-owner)
            (is-eq tx-sender (get producer batch-data))) err-unauthorized)
        
        (map-set recalls
            { recall-id: new-recall-id }
            {
                batch-id: batch-id,
                initiated-by: tx-sender,
                reason: reason,
                severity: severity,
                recall-date: recall-date,
                affected-products: affected-products,
                is-active: true
            }
        )
        
        (var-set recall-counter new-recall-id)
        (ok new-recall-id)
    )
)

;; Mark product as recalled
(define-public (mark-product-recalled (product-id uint))
    (let
        (
            (product-data (unwrap! (get-product product-id) err-not-found))
        )
        (asserts! (or 
            (is-eq tx-sender contract-owner)
            (is-eq tx-sender (get producer product-data))) err-unauthorized)
        
        (map-set products
            { product-id: product-id }
            (merge product-data { is-recalled: true, quality-score: u0 })
        )
        
        (ok true)
    )
)

;; Set allergen information
(define-public (set-allergen-info
    (product-id uint)
    (contains-gluten bool)
    (contains-dairy bool)
    (contains-nuts bool)
    (contains-soy bool)
    (contains-eggs bool)
    (other-allergens (string-ascii 200)))
    (let
        (
            (product-data (unwrap! (get-product product-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get producer product-data)) err-unauthorized)
        
        (map-set allergen-info
            { product-id: product-id }
            {
                contains-gluten: contains-gluten,
                contains-dairy: contains-dairy,
                contains-nuts: contains-nuts,
                contains-soy: contains-soy,
                contains-eggs: contains-eggs,
                other-allergens: other-allergens
            }
        )
        
        (ok true)
    )
)

;; Submit consumer report
(define-public (submit-consumer-report
    (product-id uint)
    (report-date uint)
    (issue-type (string-ascii 100))
    (description (string-ascii 500))
    (severity uint))
    (let
        (
            (product-data (unwrap! (get-product product-id) err-not-found))
            (current-count (get count (default-to { count: u0 }
                (map-get? report-count { product-id: product-id }))))
            (new-report-id (+ current-count u1))
        )
        (map-set consumer-reports
            { product-id: product-id, report-id: new-report-id }
            {
                reporter: tx-sender,
                report-date: report-date,
                issue-type: issue-type,
                description: description,
                severity: severity,
                resolved: false
            }
        )
        
        (map-set report-count
            { product-id: product-id }
            { count: new-report-id }
        )
        
        ;; Reduce quality score based on severity
        (map-set products
            { product-id: product-id }
            (merge product-data {
                quality-score: (if (>= (get quality-score product-data) severity)
                    (- (get quality-score product-data) severity)
                    u0)
            })
        )
        
        (ok new-report-id)
    )
)

;; Transfer product custody
(define-public (transfer-custody (product-id uint) (new-handler principal))
    (let
        (
            (product-data (unwrap! (get-product product-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get current-handler product-data)) err-unauthorized)
        (asserts! (is-participant-verified new-handler) err-invalid-participant)
        (asserts! (not (get is-recalled product-data)) err-recall-active)
        
        (map-set products
            { product-id: product-id }
            (merge product-data { current-handler: new-handler })
        )
        
        (ok true)
    )
)

;; Add product certification
(define-public (add-certification
    (product-id uint)
    (cert-type (string-ascii 50))
    (issue-date uint)
    (expiry-date uint)
    (cert-number (string-ascii 100)))
    (let
        (
            (product-data (unwrap! (get-product product-id) err-not-found))
        )
        (asserts! (is-participant-verified tx-sender) err-invalid-participant)
        
        (map-set product-certifications
            { product-id: product-id, cert-type: cert-type }
            {
                issued-by: tx-sender,
                issue-date: issue-date,
                expiry-date: expiry-date,
                cert-number: cert-number,
                is-valid: true
            }
        )
        
        (ok true)
    )
)

;; Resolve consumer report
(define-public (resolve-consumer-report (product-id uint) (report-id uint))
    (let
        (
            (report-data (unwrap! (map-get? consumer-reports 
                { product-id: product-id, report-id: report-id }) err-not-found))
            (product-data (unwrap! (get-product product-id) err-not-found))
        )
        (asserts! (or
            (is-eq tx-sender contract-owner)
            (is-eq tx-sender (get producer product-data))) err-unauthorized)
        
        (map-set consumer-reports
            { product-id: product-id, report-id: report-id }
            (merge report-data { resolved: true })
        )
        
        (ok true)
    )
)