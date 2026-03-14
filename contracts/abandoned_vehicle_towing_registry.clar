;; title: abandoned_vehicle_towing_registry
;; version: 1.0.0
;; summary: Smart contract for Abandoned Vehicle Towing Registry

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-ALREADY-EXISTS u409)
(define-constant ERR-INVALID-STATUS u400)

(define-data-var contract-owner principal tx-sender)
(define-data-var total-vehicles uint u0)

(define-map vehicles
  { vehicle-id: uint }
  {
    license-plate: (string-ascii 20),
    location: (string-ascii 100),
    status: (string-ascii 20),
    tow-operator: principal,
    reported-by: principal,
    created-at: uint,
    updated-at: uint
  }
)

(define-map vehicle-lookup
  { license-plate: (string-ascii 20) }
  { vehicle-id: uint }
)

(define-map tow-operators
  { operator: principal }
  { active: bool, name: (string-ascii 50) }
)

(define-public (register-tow-operator (operator principal) (name (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) (err ERR-UNAUTHORIZED))
    (map-set tow-operators
      { operator: operator }
      { active: true, name: name }
    )
    (ok true)
  )
)

(define-public (report-abandoned-vehicle (license-plate (string-ascii 20)) (location (string-ascii 100)))
  (begin
    (asserts! (is-none (map-get? vehicle-lookup { license-plate: license-plate })) (err ERR-ALREADY-EXISTS))
    (let ((vehicle-id (+ (var-get total-vehicles) u1)))
      (map-set vehicles
        { vehicle-id: vehicle-id }
        {
          license-plate: license-plate,
          location: location,
          status: "reported",
          tow-operator: tx-sender,
          reported-by: tx-sender,
          created-at: burn-block-height,
          updated-at: burn-block-height
        }
      )
      (map-set vehicle-lookup { license-plate: license-plate } { vehicle-id: vehicle-id })
      (var-set total-vehicles vehicle-id)
      (ok vehicle-id)
    )
  )
)

(define-public (update-vehicle-status (vehicle-id uint) (new-status (string-ascii 20)))
  (begin
    (let ((vehicle (map-get? vehicles { vehicle-id: vehicle-id })))
      (asserts! (is-some vehicle) (err ERR-NOT-FOUND))
      (asserts! (is-eq tx-sender (get tow-operator (unwrap! vehicle (err ERR-NOT-FOUND)))) (err ERR-UNAUTHORIZED))
      (asserts! (or (is-eq new-status "towed") (is-eq new-status "released") (is-eq new-status "reported")) (err ERR-INVALID-STATUS))
      (let ((current-vehicle (unwrap! vehicle (err ERR-NOT-FOUND))))
        (map-set vehicles
          { vehicle-id: vehicle-id }
          (merge current-vehicle { status: new-status, updated-at: burn-block-height })
        )
        (ok true)
      )
    )
  )
)

(define-public (claim-vehicle (vehicle-id uint) (operator principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) (err ERR-UNAUTHORIZED))
    (let ((vehicle (map-get? vehicles { vehicle-id: vehicle-id })))
      (asserts! (is-some vehicle) (err ERR-NOT-FOUND))
      (asserts! (is-some (map-get? tow-operators { operator: operator })) (err ERR-NOT-FOUND))
      (let ((current-vehicle (unwrap! vehicle (err ERR-NOT-FOUND))))
        (map-set vehicles
          { vehicle-id: vehicle-id }
          (merge current-vehicle { tow-operator: operator, updated-at: burn-block-height })
        )
        (ok true)
      )
    )
  )
)

(define-read-only (get-vehicle (vehicle-id uint))
  (map-get? vehicles { vehicle-id: vehicle-id })
)

(define-read-only (get-vehicle-by-plate (license-plate (string-ascii 20)))
  (let ((lookup (map-get? vehicle-lookup { license-plate: license-plate })))
    (match lookup
      lookup-val (ok (map-get? vehicles { vehicle-id: (get vehicle-id lookup-val) }))
      (err ERR-NOT-FOUND)
    )
  )
)

(define-read-only (is-operator-active (operator principal))
  (let ((op-data (map-get? tow-operators { operator: operator })))
    (match op-data
      op-val (ok (get active op-val))
      (err ERR-NOT-FOUND)
    )
  )
)
