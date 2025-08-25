;; Nexus Fund - Decentralized VC Fund with Milestone Funding
;; Features: Community governance, milestone-based releases, profit sharing, risk scoring

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-unauthorized (err u100))
(define-constant err-insufficient-funds (err u101))
(define-constant err-project-exists (err u102))
(define-constant err-project-not-found (err u103))
(define-constant err-milestone-not-found (err u104))
(define-constant err-already-voted (err u105))
(define-constant err-voting-closed (err u106))
(define-constant err-invalid-milestone (err u107))
(define-constant err-max-investors (err u108))
(define-constant err-min-investment (err u109))
(define-constant err-funding-closed (err u110))
(define-constant err-already-claimed (err u111))
(define-constant err-paused (err u112))

;; Protocol Parameters
(define-constant min-investment u10000000) ;; 10 STX minimum
(define-constant max-investors-per-project u500)
(define-constant voting-period u1008) ;; ~7 days
(define-constant vesting-period u52560) ;; ~365 days
(define-constant management-fee u200) ;; 2% annual
(define-constant performance-fee u2000) ;; 20% of profits
(define-constant quorum-percentage u3000) ;; 30% quorum required
(define-constant approval-threshold u6000) ;; 60% approval needed
(define-constant max-milestones u10)
(define-constant risk-score-threshold u600) ;; Minimum risk score of 600/1000

;; Data Variables
(define-data-var project-counter uint u0)
(define-data-var total-funds-raised uint u0)
(define-data-var total-funds-deployed uint u0)
(define-data-var total-returns uint u0)
(define-data-var fund-paused bool false)
(define-data-var treasury-balance uint u0)
(define-data-var next-distribution-block uint u0)

;; Data Maps
(define-map projects
    uint ;; project-id
    {
        name: (string-ascii 100),
        description: (string-ascii 500),
        team-wallet: principal,
        funding-goal: uint,
        funds-raised: uint,
        funds-released: uint,
        start-block: uint,
        end-block: uint,
        is-active: bool,
        risk-score: uint,
        return-multiple: uint,
        milestone-count: uint,
        current-milestone: uint
    })

(define-map milestones
    { project-id: uint, milestone-id: uint }
    {
        description: (string-ascii 200),
        funding-amount: uint,
        deadline: uint,
        deliverables: (string-ascii 500),
        is-completed: bool,
        is-approved: bool,
        votes-for: uint,
        votes-against: uint,
        evidence-uri: (optional (string-ascii 256))
    })

(define-map investors
    principal
    {
        total-invested: uint,
        total-returns: uint,
        active-investments: uint,
        risk-tolerance: uint,
        joined-at: uint,
        tier: (string-ascii 20)
    })

(define-map investments
    { investor: principal, project-id: uint }
    {
        amount: uint,
        invested-at: uint,
        returns-claimed: uint,
        is-exited: bool,
        voting-power: uint
    })

(define-map votes
    { project-id: uint, milestone-id: uint, voter: principal }
    {
        vote: bool,
        voted-at: uint,
        weight: uint
    })

(define-map project-metrics
    uint ;; project-id
    {
        total-investors: uint,
        avg-investment: uint,
        completion-rate: uint,
        roi: int,
        last-update: uint
    })

(define-map fund-statistics
    uint ;; period (year)
    {
        projects-funded: uint,
        total-deployed: uint,
        total-returned: uint,
        success-rate: uint,
        avg-roi: int
    })

(define-map investor-tiers
    (string-ascii 20)
    {
        min-investment: uint,
        voting-multiplier: uint,
        fee-discount: uint,
        priority-access: bool
    })

;; Initialize investor tiers
(map-set investor-tiers "bronze" { min-investment: u10000000, voting-multiplier: u100, fee-discount: u0, priority-access: false })
(map-set investor-tiers "silver" { min-investment: u100000000, voting-multiplier: u120, fee-discount: u500, priority-access: false })
(map-set investor-tiers "gold" { min-investment: u500000000, voting-multiplier: u150, fee-discount: u1000, priority-access: true })
(map-set investor-tiers "platinum" { min-investment: u1000000000, voting-multiplier: u200, fee-discount: u1500, priority-access: true })

;; Private Functions
(define-private (calculate-voting-power (amount uint) (tier (string-ascii 20)))
    (match (map-get? investor-tiers tier)
        tier-info (/ (* amount (get voting-multiplier tier-info)) u100)
        amount))

(define-private (calculate-risk-score (project-id uint))
    ;; Simplified risk scoring - in production would use more factors
    (let ((base-score u500))
        (+ base-score (/ project-id u10))))

(define-private (calculate-returns (investment uint) (multiple uint))
    (/ (* investment multiple) u100))

(define-private (get-investor-tier (total-invested uint))
    (if (>= total-invested u1000000000)
        "platinum"
        (if (>= total-invested u500000000)
            "gold"
            (if (>= total-invested u100000000)
                "silver"
                "bronze"))))

(define-private (calculate-management-fee (amount uint) (blocks uint))
    (/ (* (* amount management-fee) blocks) (* u52560 u10000)))

(define-private (calculate-performance-fee (profit uint))
    (/ (* profit performance-fee) u10000))

;; Read-only Functions
(define-read-only (get-project (project-id uint))
    (ok (map-get? projects project-id)))

(define-read-only (get-milestone (project-id uint) (milestone-id uint))
    (ok (map-get? milestones { project-id: project-id, milestone-id: milestone-id })))

(define-read-only (get-investor-info (investor principal))
    (ok (map-get? investors investor)))

(define-read-only (get-investment (investor principal) (project-id uint))
    (ok (map-get? investments { investor: investor, project-id: project-id })))

(define-read-only (get-project-metrics (project-id uint))
    (ok (map-get? project-metrics project-id)))

(define-read-only (get-fund-statistics (period uint))
    (ok (map-get? fund-statistics period)))

(define-read-only (calculate-investor-returns (investor principal) (project-id uint))
    (match (map-get? investments { investor: investor, project-id: project-id })
        investment (match (map-get? projects project-id)
                      project (ok (calculate-returns (get amount investment) 
                                                   (get return-multiple project)))
                      (err err-project-not-found))
        (err err-project-not-found)))

(define-read-only (get-voting-power (investor principal) (project-id uint))
    (match (map-get? investments { investor: investor, project-id: project-id })
        investment (ok (get voting-power investment))
        (ok u0)))

(define-read-only (get-treasury-balance)
    (ok (var-get treasury-balance)))

(define-read-only (get-fund-stats)
    (ok {
        total-raised: (var-get total-funds-raised),
        total-deployed: (var-get total-funds-deployed),
        total-returns: (var-get total-returns),
        treasury: (var-get treasury-balance),
        is-paused: (var-get fund-paused)
    }))

;; Public Functions
(define-public (create-project (name (string-ascii 100)) 
                              (description (string-ascii 500))
                              (funding-goal uint)
                              (funding-duration uint))
    (let ((project-id (+ (var-get project-counter) u1))
          (risk-score (calculate-risk-score project-id)))
        
        ;; Validations
        (asserts! (not (var-get fund-paused)) err-paused)
        (asserts! (> funding-goal u0) err-insufficient-funds)
        (asserts! (>= risk-score risk-score-threshold) err-unauthorized)
        
        ;; Create project
        (map-set projects project-id {
            name: name,
            description: description,
            team-wallet: tx-sender,
            funding-goal: funding-goal,
            funds-raised: u0,
            funds-released: u0,
            start-block: burn-block-height,
            end-block: (+ burn-block-height funding-duration),
            is-active: true,
            risk-score: risk-score,
            return-multiple: u100,
            milestone-count: u0,
            current-milestone: u0
        })
        
        ;; Initialize metrics
        (map-set project-metrics project-id {
            total-investors: u0,
            avg-investment: u0,
            completion-rate: u0,
            roi: 0,
            last-update: burn-block-height
        })
        
        ;; Update counter
        (var-set project-counter project-id)
        
        (ok project-id)))

(define-public (add-milestone (project-id uint)
                             (description (string-ascii 200))
                             (funding-amount uint)
                             (deadline uint)
                             (deliverables (string-ascii 500)))
    (let ((project (unwrap! (map-get? projects project-id) err-project-not-found))
          (milestone-id (+ (get milestone-count project) u1)))
        
        ;; Validations
        (asserts! (is-eq tx-sender (get team-wallet project)) err-unauthorized)
        (asserts! (< milestone-id max-milestones) err-invalid-milestone)
        (asserts! (get is-active project) err-funding-closed)
        
        ;; Create milestone
        (map-set milestones 
                { project-id: project-id, milestone-id: milestone-id }
                {
                    description: description,
                    funding-amount: funding-amount,
                    deadline: deadline,
                    deliverables: deliverables,
                    is-completed: false,
                    is-approved: false,
                    votes-for: u0,
                    votes-against: u0,
                    evidence-uri: none
                })
        
        ;; Update project
        (map-set projects project-id
                (merge project {
                    milestone-count: milestone-id
                }))
        
        (ok milestone-id)))

(define-public (invest (project-id uint) (amount uint))
    (let ((project (unwrap! (map-get? projects project-id) err-project-not-found))
          (investor-info (default-to { total-invested: u0, total-returns: u0, 
                                      active-investments: u0, risk-tolerance: u500,
                                      joined-at: burn-block-height, tier: "bronze" }
                                    (map-get? investors tx-sender)))
          (metrics (unwrap! (map-get? project-metrics project-id) err-project-not-found)))
        
        ;; Validations
        (asserts! (not (var-get fund-paused)) err-paused)
        (asserts! (>= amount min-investment) err-min-investment)
        (asserts! (get is-active project) err-funding-closed)
        (asserts! (<= burn-block-height (get end-block project)) err-funding-closed)
        (asserts! (<= (+ (get funds-raised project) amount) (get funding-goal project)) err-insufficient-funds)
        (asserts! (< (get total-investors metrics) max-investors-per-project) err-max-investors)
        
        ;; Transfer funds
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        
        ;; Calculate tier and voting power
        (let ((new-total-invested (+ (get total-invested investor-info) amount))
              (new-tier (get-investor-tier new-total-invested))
              (voting-power (calculate-voting-power amount new-tier)))
            
            ;; Create/update investment
            (map-set investments 
                    { investor: tx-sender, project-id: project-id }
                    {
                        amount: amount,
                        invested-at: burn-block-height,
                        returns-claimed: u0,
                        is-exited: false,
                        voting-power: voting-power
                    })
            
            ;; Update investor info
            (map-set investors tx-sender
                    (merge investor-info {
                        total-invested: new-total-invested,
                        active-investments: (+ (get active-investments investor-info) u1),
                        tier: new-tier
                    }))
            
            ;; Update project
            (map-set projects project-id
                    (merge project {
                        funds-raised: (+ (get funds-raised project) amount)
                    }))
            
            ;; Update metrics
            (map-set project-metrics project-id
                    (merge metrics {
                        total-investors: (+ (get total-investors metrics) u1),
                        avg-investment: (/ (+ (get funds-raised project) amount) 
                                          (+ (get total-investors metrics) u1))
                    }))
            
            ;; Update global stats
            (var-set total-funds-raised (+ (var-get total-funds-raised) amount))
            (var-set treasury-balance (+ (var-get treasury-balance) amount))
            
            (ok true))))

(define-public (vote-milestone (project-id uint) (milestone-id uint) (approve bool))
    (let ((project (unwrap! (map-get? projects project-id) err-project-not-found))
          (milestone (unwrap! (map-get? milestones { project-id: project-id, milestone-id: milestone-id })
                            err-milestone-not-found))
          (investment (unwrap! (map-get? investments { investor: tx-sender, project-id: project-id })
                             err-unauthorized)))
        
        ;; Validations
        (asserts! (not (get is-approved milestone)) err-voting-closed)
        (asserts! (is-none (map-get? votes { project-id: project-id, milestone-id: milestone-id, voter: tx-sender }))
                 err-already-voted)
        
        ;; Record vote
        (map-set votes 
                { project-id: project-id, milestone-id: milestone-id, voter: tx-sender }
                {
                    vote: approve,
                    voted-at: burn-block-height,
                    weight: (get voting-power investment)
                })
        
        ;; Update milestone votes
        (map-set milestones 
                { project-id: project-id, milestone-id: milestone-id }
                (merge milestone {
                    votes-for: (if approve 
                                (+ (get votes-for milestone) (get voting-power investment))
                                (get votes-for milestone)),
                    votes-against: (if approve
                                    (get votes-against milestone)
                                    (+ (get votes-against milestone) (get voting-power investment)))
                }))
        
        ;; Check if milestone should be approved
        (let ((total-votes (+ (get votes-for milestone) (get votes-against milestone)))
              (approval-votes (get votes-for milestone)))
            (if (and (>= total-votes (/ (* (get funds-raised project) quorum-percentage) u10000))
                     (>= approval-votes (/ (* total-votes approval-threshold) u10000)))
                ;; Approve and release funds
                (begin
                    (map-set milestones 
                            { project-id: project-id, milestone-id: milestone-id }
                            (merge milestone { is-approved: true }))
                    (release-milestone-funds project-id milestone-id))
                (ok false)))))

(define-private (release-milestone-funds (project-id uint) (milestone-id uint))
    (let ((project (unwrap! (map-get? projects project-id) err-project-not-found))
          (milestone (unwrap! (map-get? milestones { project-id: project-id, milestone-id: milestone-id })
                            err-milestone-not-found)))
        
        ;; Transfer funds to project
        (try! (as-contract (stx-transfer? (get funding-amount milestone) 
                                         tx-sender 
                                         (get team-wallet project))))
        
        ;; Update project
        (map-set projects project-id
                (merge project {
                    funds-released: (+ (get funds-released project) (get funding-amount milestone)),
                    current-milestone: milestone-id
                }))
        
        ;; Update treasury
        (var-set treasury-balance (- (var-get treasury-balance) (get funding-amount milestone)))
        (var-set total-funds-deployed (+ (var-get total-funds-deployed) (get funding-amount milestone)))
        
        (ok true)))

(define-public (submit-milestone-evidence (project-id uint) (milestone-id uint) (evidence-uri (string-ascii 256)))
    (let ((project (unwrap! (map-get? projects project-id) err-project-not-found))
          (milestone (unwrap! (map-get? milestones { project-id: project-id, milestone-id: milestone-id })
                            err-milestone-not-found)))
        
        ;; Validations
        (asserts! (is-eq tx-sender (get team-wallet project)) err-unauthorized)
        (asserts! (not (get is-completed milestone)) err-already-claimed)
        
        ;; Update milestone
        (map-set milestones 
                { project-id: project-id, milestone-id: milestone-id }
                (merge milestone {
                    is-completed: true,
                    evidence-uri: (some evidence-uri)
                }))
        
        ;; Update project metrics
        (match (map-get? project-metrics project-id)
            metrics (map-set project-metrics project-id
                           (merge metrics {
                               completion-rate: (/ (* milestone-id u100) (get milestone-count project))
                           }))
            true)
        
        (ok true)))

(define-public (claim-returns (project-id uint))
    (let ((project (unwrap! (map-get? projects project-id) err-project-not-found))
          (investment (unwrap! (map-get? investments { investor: tx-sender, project-id: project-id })
                             err-unauthorized)))
        
        ;; Validations
        (asserts! (> (get return-multiple project) u100) err-insufficient-funds)
        (asserts! (not (get is-exited investment)) err-already-claimed)
        
        ;; Calculate returns
        (let ((returns (calculate-returns (get amount investment) (get return-multiple project)))
              (profit (- returns (get amount investment)))
              (perf-fee (calculate-performance-fee profit))
              (net-returns (- returns perf-fee)))
            
            ;; Transfer returns
            (try! (as-contract (stx-transfer? net-returns tx-sender tx-sender)))
            
            ;; Update investment
            (map-set investments 
                    { investor: tx-sender, project-id: project-id }
                    (merge investment {
                        returns-claimed: net-returns,
                        is-exited: true
                    }))
            
            ;; Update investor stats
            (match (map-get? investors tx-sender)
                investor-info (map-set investors tx-sender
                                     (merge investor-info {
                                         total-returns: (+ (get total-returns investor-info) net-returns),
                                         active-investments: (- (get active-investments investor-info) u1)
                                     }))
                true)
            
            ;; Update global stats
            (var-set total-returns (+ (var-get total-returns) net-returns))
            (var-set treasury-balance (+ (var-get treasury-balance) perf-fee))
            
            (ok net-returns))))

(define-public (update-project-returns (project-id uint) (return-multiple uint))
    (let ((project (unwrap! (map-get? projects project-id) err-project-not-found)))
        
        ;; Only team can update returns
        (asserts! (is-eq tx-sender (get team-wallet project)) err-unauthorized)
        
        ;; Update project
        (map-set projects project-id
                (merge project {
                    return-multiple: return-multiple
                }))
        
        ;; Update metrics
        (match (map-get? project-metrics project-id)
            metrics (map-set project-metrics project-id
                           (merge metrics {
                               roi: (to-int (- return-multiple u100)),
                               last-update: burn-block-height
                           }))
            true)
        
        (ok true)))

(define-public (emergency-withdraw (project-id uint))
    ;; Allow investors to withdraw in emergency
    (let ((investment (unwrap! (map-get? investments { investor: tx-sender, project-id: project-id })
                             err-unauthorized))
          (project (unwrap! (map-get? projects project-id) err-project-not-found)))
        
        ;; Only if project failed or abandoned
        (asserts! (or (not (get is-active project))
                     (> burn-block-height (+ (get end-block project) u52560)))
                 err-unauthorized)
        
        ;; Calculate refund with penalty
        (let ((refund-amount (/ (* (get amount investment) u90) u100))) ;; 90% refund
            
            ;; Transfer refund
            (try! (as-contract (stx-transfer? refund-amount tx-sender tx-sender)))
            
            ;; Mark as exited
            (map-set investments 
                    { investor: tx-sender, project-id: project-id }
                    (merge investment { is-exited: true }))
            
            (ok refund-amount))))

;; Admin Functions
(define-public (pause-fund)
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
        (var-set fund-paused true)
        (ok true)))

(define-public (unpause-fund)
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
        (var-set fund-paused false)
        (ok true)))

(define-public (withdraw-management-fees)
    (let ((blocks-since-distribution (- burn-block-height (var-get next-distribution-block)))
          (fee-amount (calculate-management-fee (var-get treasury-balance) blocks-since-distribution)))
        
        (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
        (asserts! (> blocks-since-distribution u4320) err-unauthorized) ;; Monthly distribution
        
        ;; Transfer fees
        (try! (as-contract (stx-transfer? fee-amount tx-sender contract-owner)))
        
        ;; Update next distribution
        (var-set next-distribution-block burn-block-height)
        (var-set treasury-balance (- (var-get treasury-balance) fee-amount))
        
        (ok fee-amount)))
