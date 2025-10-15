;; Streaming Royalty Distributor
;; Distributes music streaming royalties directly to artists with transparent tracking

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-unauthorized (err u401))
(define-constant err-not-found (err u404))
(define-constant err-invalid-amount (err u400))
(define-constant err-insufficient-balance (err u402))
(define-constant err-already-exists (err u409))

;; Data Variables
(define-data-var platform-fee-percentage uint u5) ;; 5% platform fee
(define-data-var total-streams uint u0)
(define-data-var total-royalties-distributed uint u0)

;; Data Maps
(define-map artists principal {
    name: (string-ascii 50),
    total-streams: uint,
    total-earnings: uint,
    active: bool,
    registration-block: uint
})

(define-map tracks uint {
    artist: principal,
    title: (string-ascii 100),
    content-hash: (string-ascii 64),
    streams: uint,
    royalty-rate: uint, ;; per 1000 streams in micro-STX
    active: bool,
    created-block: uint
})

(define-map track-streams {track-id: uint, listener: principal} {
    stream-count: uint,
    last-stream-block: uint,
    total-paid: uint
})

(define-map royalty-pools principal uint) ;; Artist pending royalties

;; Track ID counter
(define-data-var next-track-id uint u1)

;; Read-only functions
(define-read-only (get-artist (artist-address principal))
    (map-get? artists artist-address)
)

(define-read-only (get-track (track-id uint))
    (map-get? tracks track-id)
)

(define-read-only (get-track-streams (track-id uint) (listener principal))
    (map-get? track-streams {track-id: track-id, listener: listener})
)

(define-read-only (get-royalty-pool (artist principal))
    (default-to u0 (map-get? royalty-pools artist))
)

(define-read-only (get-platform-stats)
    {
        total-streams: (var-get total-streams),
        total-royalties-distributed: (var-get total-royalties-distributed),
        platform-fee-percentage: (var-get platform-fee-percentage),
        next-track-id: (var-get next-track-id)
    }
)

(define-read-only (calculate-royalty (track-id uint) (stream-count uint))
    (match (map-get? tracks track-id)
        track-info (let (
            (royalty-rate (get royalty-rate track-info))
            (gross-royalty (* stream-count royalty-rate))
            (platform-fee (/ (* gross-royalty (var-get platform-fee-percentage)) u100))
            (net-royalty (- gross-royalty platform-fee))
        )
        {
            gross-royalty: gross-royalty,
            platform-fee: platform-fee,
            net-royalty: net-royalty
        })
        {
            gross-royalty: u0,
            platform-fee: u0,
            net-royalty: u0
        }
    )
)

;; Public functions
(define-public (register-artist (name (string-ascii 50)))
    (let ((artist-data {
        name: name,
        total-streams: u0,
        total-earnings: u0,
        active: true,
        registration-block: stacks-block-height
    }))
    (asserts! (is-none (map-get? artists tx-sender)) err-already-exists)
    (map-set artists tx-sender artist-data)
    (ok true))
)

(define-public (add-track 
    (title (string-ascii 100)) 
    (content-hash (string-ascii 64)) 
    (royalty-rate uint))
    (let ((track-id (var-get next-track-id))
          (track-data {
            artist: tx-sender,
            title: title,
            content-hash: content-hash,
            streams: u0,
            royalty-rate: royalty-rate,
            active: true,
            created-block: stacks-block-height
          }))
    (asserts! (is-some (map-get? artists tx-sender)) err-unauthorized)
    (asserts! (> royalty-rate u0) err-invalid-amount)
    (map-set tracks track-id track-data)
    (var-set next-track-id (+ track-id u1))
    (ok track-id))
)

(define-public (stream-track (track-id uint))
    (let ((track-info (unwrap! (map-get? tracks track-id) err-not-found))
          (artist-address (get artist track-info))
          (current-streams (default-to {stream-count: u0, last-stream-block: u0, total-paid: u0}
                           (map-get? track-streams {track-id: track-id, listener: tx-sender}))))
    (asserts! (get active track-info) err-not-found)
    (asserts! (is-some (map-get? artists artist-address)) err-not-found)
    
    ;; Update stream count
    (map-set track-streams 
        {track-id: track-id, listener: tx-sender}
        {
            stream-count: (+ (get stream-count current-streams) u1),
            last-stream-block: stacks-block-height,
            total-paid: (get total-paid current-streams)
        })
    
    ;; Update track streams
    (map-set tracks track-id 
        (merge track-info {streams: (+ (get streams track-info) u1)}))
    
    ;; Update total streams
    (var-set total-streams (+ (var-get total-streams) u1))
    
    ;; Update artist total streams
    (match (map-get? artists artist-address)
        artist-info (map-set artists artist-address
            (merge artist-info {total-streams: (+ (get total-streams artist-info) u1)}))
        false)
    
    (ok true))
)

(define-public (pay-royalties (track-id uint))
    (let ((track-info (unwrap! (map-get? tracks track-id) err-not-found))
          (artist-address (get artist track-info))
          (royalty-rate (get royalty-rate track-info))
          (streams (get streams track-info)))
    (asserts! (> streams u0) err-invalid-amount)
    (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
    
    (let ((royalty-calc (calculate-royalty track-id streams))
          (net-royalty (get net-royalty royalty-calc))
          (current-pool (get-royalty-pool artist-address)))
        
        ;; Add to royalty pool
        (map-set royalty-pools artist-address (+ current-pool net-royalty))
        
        ;; Update total royalties distributed
        (var-set total-royalties-distributed 
            (+ (var-get total-royalties-distributed) net-royalty))
        
        (ok net-royalty)))
)

(define-public (claim-royalties)
    (let ((pending-royalties (get-royalty-pool tx-sender)))
    (asserts! (> pending-royalties u0) err-insufficient-balance)
    (asserts! (is-some (map-get? artists tx-sender)) err-unauthorized)
    
    ;; Clear royalty pool
    (map-set royalty-pools tx-sender u0)
    
    ;; Update artist earnings
    (match (map-get? artists tx-sender)
        artist-info (map-set artists tx-sender
            (merge artist-info {total-earnings: (+ (get total-earnings artist-info) pending-royalties)}))
        false)
    
    ;; Transfer STX to artist (simulated with print for testnet)
    (print {action: "royalty-payout", artist: tx-sender, amount: pending-royalties})
    (ok pending-royalties))
)

(define-public (update-platform-fee (new-fee uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
        (asserts! (<= new-fee u20) err-invalid-amount) ;; Max 20% fee
        (var-set platform-fee-percentage new-fee)
        (ok true))
)

(define-public (deactivate-track (track-id uint))
    (let ((track-info (unwrap! (map-get? tracks track-id) err-not-found)))
    (asserts! (is-eq tx-sender (get artist track-info)) err-unauthorized)
    (map-set tracks track-id (merge track-info {active: false}))
    (ok true))
)

(define-public (deactivate-artist)
    (let ((artist-info (unwrap! (map-get? artists tx-sender) err-not-found)))
    (map-set artists tx-sender (merge artist-info {active: false}))
    (ok true))
)

;; title: streaming-royalty-distributor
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

