;; Fan Funding Coordinator
;; Coordinates fan funding for new albums and artist projects with transparent tracking

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-unauthorized (err u401))
(define-constant err-not-found (err u404))
(define-constant err-invalid-amount (err u400))
(define-constant err-insufficient-balance (err u402))
(define-constant err-already-exists (err u409))
(define-constant err-campaign-expired (err u410))
(define-constant err-campaign-not-funded (err u411))
(define-constant err-campaign-already-funded (err u412))

;; Data Variables
(define-data-var platform-commission uint u3) ;; 3% commission on successful campaigns
(define-data-var total-campaigns uint u0)
(define-data-var total-funds-raised uint u0)

;; Data Maps
(define-map campaigns uint {
    artist: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    funding-goal: uint,
    current-funding: uint,
    deadline-block: uint,
    rewards-distributed: bool,
    campaign-status: (string-ascii 20), ;; "active", "funded", "expired", "completed"
    created-block: uint
})

(define-map campaign-backers {campaign-id: uint, backer: principal} {
    amount-backed: uint,
    rewards-claimed: bool,
    backing-block: uint,
    tier-level: uint ;; 1-5 for different reward tiers
})

(define-map reward-tiers {campaign-id: uint, tier: uint} {
    min-amount: uint,
    reward-description: (string-ascii 200),
    max-backers: uint,
    current-backers: uint,
    active: bool
})

(define-map exclusive-content {campaign-id: uint, content-id: uint} {
    title: (string-ascii 100),
    content-hash: (string-ascii 64),
    tier-requirement: uint,
    created-block: uint
})

;; Campaign ID counter
(define-data-var next-campaign-id uint u1)
(define-data-var next-content-id uint u1)

;; Read-only functions
(define-read-only (get-campaign (campaign-id uint))
    (map-get? campaigns campaign-id)
)

(define-read-only (get-campaign-backer (campaign-id uint) (backer principal))
    (map-get? campaign-backers {campaign-id: campaign-id, backer: backer})
)

(define-read-only (get-reward-tier (campaign-id uint) (tier uint))
    (map-get? reward-tiers {campaign-id: campaign-id, tier: tier})
)

(define-read-only (get-exclusive-content (campaign-id uint) (content-id uint))
    (map-get? exclusive-content {campaign-id: campaign-id, content-id: content-id})
)

(define-read-only (get-platform-stats)
    {
        total-campaigns: (var-get total-campaigns),
        total-funds-raised: (var-get total-funds-raised),
        platform-commission: (var-get platform-commission),
        next-campaign-id: (var-get next-campaign-id)
    }
)

(define-read-only (calculate-tier (campaign-id uint) (amount uint))
    (let ((tier-1 (map-get? reward-tiers {campaign-id: campaign-id, tier: u1}))
          (tier-2 (map-get? reward-tiers {campaign-id: campaign-id, tier: u2}))
          (tier-3 (map-get? reward-tiers {campaign-id: campaign-id, tier: u3}))
          (tier-4 (map-get? reward-tiers {campaign-id: campaign-id, tier: u4}))
          (tier-5 (map-get? reward-tiers {campaign-id: campaign-id, tier: u5})))
        
        (if (and (is-some tier-5) (>= amount (get min-amount (unwrap-panic tier-5))))
            u5
            (if (and (is-some tier-4) (>= amount (get min-amount (unwrap-panic tier-4))))
                u4
                (if (and (is-some tier-3) (>= amount (get min-amount (unwrap-panic tier-3))))
                    u3
                    (if (and (is-some tier-2) (>= amount (get min-amount (unwrap-panic tier-2))))
                        u2
                        (if (and (is-some tier-1) (>= amount (get min-amount (unwrap-panic tier-1))))
                            u1
                            u0))))))
)

;; Public functions
(define-public (create-campaign 
    (title (string-ascii 100))
    (description (string-ascii 500))
    (funding-goal uint)
    (duration-blocks uint))
    (let ((campaign-id (var-get next-campaign-id))
          (campaign-data {
            artist: tx-sender,
            title: title,
            description: description,
            funding-goal: funding-goal,
            current-funding: u0,
            deadline-block: (+ stacks-block-height duration-blocks),
            rewards-distributed: false,
            campaign-status: "active",
            created-block: stacks-block-height
          }))
    (asserts! (> funding-goal u0) err-invalid-amount)
    (asserts! (> duration-blocks u0) err-invalid-amount)
    
    (map-set campaigns campaign-id campaign-data)
    (var-set next-campaign-id (+ campaign-id u1))
    (var-set total-campaigns (+ (var-get total-campaigns) u1))
    (ok campaign-id))
)

(define-public (add-reward-tier
    (campaign-id uint)
    (tier uint)
    (min-amount uint)
    (reward-description (string-ascii 200))
    (max-backers uint))
    (let ((campaign-info (unwrap! (map-get? campaigns campaign-id) err-not-found))
          (tier-data {
            min-amount: min-amount,
            reward-description: reward-description,
            max-backers: max-backers,
            current-backers: u0,
            active: true
          }))
    (asserts! (is-eq tx-sender (get artist campaign-info)) err-unauthorized)
    (asserts! (is-eq (get campaign-status campaign-info) "active") err-unauthorized)
    (asserts! (and (<= tier u5) (> tier u0)) err-invalid-amount)
    (asserts! (> min-amount u0) err-invalid-amount)
    
    (map-set reward-tiers {campaign-id: campaign-id, tier: tier} tier-data)
    (ok true))
)

(define-public (back-campaign (campaign-id uint) (amount uint))
    (let ((campaign-info (unwrap! (map-get? campaigns campaign-id) err-not-found))
          (current-backing (default-to {amount-backed: u0, rewards-claimed: false, backing-block: u0, tier-level: u0}
                           (map-get? campaign-backers {campaign-id: campaign-id, backer: tx-sender})))
          (tier-level (calculate-tier campaign-id amount)))
    (asserts! (is-eq (get campaign-status campaign-info) "active") err-campaign-expired)
    (asserts! (< stacks-block-height (get deadline-block campaign-info)) err-campaign-expired)
    (asserts! (> amount u0) err-invalid-amount)
    
    ;; Check tier capacity if backing a specific tier
    (if (> tier-level u0)
        (let ((tier-info (unwrap! (map-get? reward-tiers {campaign-id: campaign-id, tier: tier-level}) err-not-found)))
            (asserts! (< (get current-backers tier-info) (get max-backers tier-info)) err-insufficient-balance)
            ;; Update tier backer count
            (map-set reward-tiers {campaign-id: campaign-id, tier: tier-level}
                (merge tier-info {current-backers: (+ (get current-backers tier-info) u1)}))
            true)
        true)
    
    ;; Update backer info
    (map-set campaign-backers {campaign-id: campaign-id, backer: tx-sender}
        {
            amount-backed: (+ (get amount-backed current-backing) amount),
            rewards-claimed: false,
            backing-block: stacks-block-height,
            tier-level: tier-level
        })
    
    ;; Update campaign funding
    (let ((new-funding (+ (get current-funding campaign-info) amount)))
        (map-set campaigns campaign-id
            (merge campaign-info {
                current-funding: new-funding,
                campaign-status: (if (>= new-funding (get funding-goal campaign-info))
                                   "funded"
                                   "active")
            }))
        
        ;; Update total funds raised
        (var-set total-funds-raised (+ (var-get total-funds-raised) amount))
        
        ;; Simulate STX transfer (print for testnet)
        (print {action: "campaign-backing", campaign-id: campaign-id, backer: tx-sender, amount: amount, tier: tier-level})
        (ok true)))
)

(define-public (finalize-campaign (campaign-id uint))
    (let ((campaign-info (unwrap! (map-get? campaigns campaign-id) err-not-found)))
    (asserts! (is-eq tx-sender (get artist campaign-info)) err-unauthorized)
    (asserts! (>= stacks-block-height (get deadline-block campaign-info)) err-campaign-expired)
    
    (let ((final-status (if (>= (get current-funding campaign-info) (get funding-goal campaign-info))
                           "funded"
                           "expired")))
        (map-set campaigns campaign-id
            (merge campaign-info {campaign-status: final-status}))
        
        (if (is-eq final-status "funded")
            ;; Calculate and transfer funds to artist
            (let ((commission (/ (* (get current-funding campaign-info) (var-get platform-commission)) u100))
                  (artist-payout (- (get current-funding campaign-info) commission)))
                (print {action: "campaign-success", campaign-id: campaign-id, artist: tx-sender, payout: artist-payout, commission: commission})
                (ok artist-payout))
            ;; Campaign failed - funds should be returned to backers
            (begin
                (print {action: "campaign-failed", campaign-id: campaign-id})
                (ok u0)))))
)

(define-public (add-exclusive-content
    (campaign-id uint)
    (title (string-ascii 100))
    (content-hash (string-ascii 64))
    (tier-requirement uint))
    (let ((campaign-info (unwrap! (map-get? campaigns campaign-id) err-not-found))
          (content-id (var-get next-content-id))
          (content-data {
            title: title,
            content-hash: content-hash,
            tier-requirement: tier-requirement,
            created-block: stacks-block-height
          }))
    (asserts! (is-eq tx-sender (get artist campaign-info)) err-unauthorized)
    (asserts! (is-eq (get campaign-status campaign-info) "funded") err-campaign-not-funded)
    
    (map-set exclusive-content {campaign-id: campaign-id, content-id: content-id} content-data)
    (var-set next-content-id (+ content-id u1))
    (ok content-id))
)

(define-public (claim-rewards (campaign-id uint))
    (let ((campaign-info (unwrap! (map-get? campaigns campaign-id) err-not-found))
          (backer-info (unwrap! (map-get? campaign-backers {campaign-id: campaign-id, backer: tx-sender}) err-not-found)))
    (asserts! (is-eq (get campaign-status campaign-info) "funded") err-campaign-not-funded)
    (asserts! (is-eq (get rewards-claimed backer-info) false) err-already-exists)
    
    ;; Mark rewards as claimed
    (map-set campaign-backers {campaign-id: campaign-id, backer: tx-sender}
        (merge backer-info {rewards-claimed: true}))
    
    (print {action: "rewards-claimed", campaign-id: campaign-id, backer: tx-sender, tier: (get tier-level backer-info)})
    (ok (get tier-level backer-info)))
)

(define-public (refund-backer (campaign-id uint))
    (let ((campaign-info (unwrap! (map-get? campaigns campaign-id) err-not-found))
          (backer-info (unwrap! (map-get? campaign-backers {campaign-id: campaign-id, backer: tx-sender}) err-not-found)))
    (asserts! (is-eq (get campaign-status campaign-info) "expired") err-campaign-already-funded)
    (asserts! (> (get amount-backed backer-info) u0) err-insufficient-balance)
    
    ;; Clear backer info
    (map-delete campaign-backers {campaign-id: campaign-id, backer: tx-sender})
    
    ;; Simulate STX refund (print for testnet)
    (print {action: "campaign-refund", campaign-id: campaign-id, backer: tx-sender, amount: (get amount-backed backer-info)})
    (ok (get amount-backed backer-info)))
)

(define-public (update-platform-commission (new-commission uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
        (asserts! (<= new-commission u10) err-invalid-amount) ;; Max 10% commission
        (var-set platform-commission new-commission)
        (ok true))
)

;; title: fan-funding-coordinator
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

