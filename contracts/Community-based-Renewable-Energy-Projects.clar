(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-funds (err u103))
(define-constant err-project-inactive (err u104))
(define-constant err-funding-complete (err u105))
(define-constant err-not-participant (err u106))
(define-constant err-already-claimed (err u107))
(define-constant err-no-rewards (err u108))
(define-constant err-invalid-milestone (err u109))
(define-constant err-milestone-not-ready (err u110))

(define-data-var next-project-id uint u1)
(define-data-var total-projects uint u0)
(define-data-var platform-fee-rate uint u250)

(define-map projects
    { project-id: uint }
    {
        creator: principal,
        name: (string-ascii 50),
        description: (string-ascii 200),
        target-amount: uint,
        raised-amount: uint,
        energy-capacity: uint,
        location: (string-ascii 50),
        status: (string-ascii 20),
        created-at: uint,
        deadline: uint,
        participants-count: uint,
    }
)

(define-map project-participants
    {
        project-id: uint,
        participant: principal,
    }
    {
        contribution: uint,
        energy-share: uint,
        rewards-claimed: uint,
        joined-at: uint,
    }
)

(define-map user-projects
    { user: principal }
    { project-ids: (list 50 uint) }
)

(define-map project-energy-production
    { project-id: uint }
    {
        total-produced: uint,
        last-updated: uint,
        monthly-average: uint,
    }
)

(define-map project-rewards-pool
    { project-id: uint }
    {
        total-rewards: uint,
        distributed-rewards: uint,
        reward-rate: uint,
    }
)

(define-map project-refunds
    {
        project-id: uint,
        participant: principal,
    }
    { refunded: bool }
)

(define-map project-milestones
    {
        project-id: uint,
        milestone-id: uint,
    }
    {
        description: (string-ascii 200),
        funding-percentage: uint,
        completed: bool,
        completed-at: uint,
        verified-by: (optional principal),
    }
)

(define-map project-milestone-config
    { project-id: uint }
    {
        total-milestones: uint,
        completed-milestones: uint,
        released-amount: uint,
        milestone-based: bool,
    }
)

(define-public (create-project
        (name (string-ascii 50))
        (description (string-ascii 200))
        (target-amount uint)
        (energy-capacity uint)
        (location (string-ascii 50))
        (deadline uint)
    )
    (let (
            (project-id (var-get next-project-id))
            (current-height stacks-block-height)
        )
        (asserts! (> target-amount u0) err-insufficient-funds)
        (asserts! (> energy-capacity u0) err-insufficient-funds)
        (asserts! (> deadline current-height) err-insufficient-funds)

        (map-set projects { project-id: project-id } {
            creator: tx-sender,
            name: name,
            description: description,
            target-amount: target-amount,
            raised-amount: u0,
            energy-capacity: energy-capacity,
            location: location,
            status: "funding",
            created-at: current-height,
            deadline: deadline,
            participants-count: u0,
        })

        (map-set project-rewards-pool { project-id: project-id } {
            total-rewards: u0,
            distributed-rewards: u0,
            reward-rate: u100,
        })

        (map-set project-milestone-config { project-id: project-id } {
            total-milestones: u0,
            completed-milestones: u0,
            released-amount: u0,
            milestone-based: false,
        })

        (var-set next-project-id (+ project-id u1))
        (var-set total-projects (+ (var-get total-projects) u1))

        (ok project-id)
    )
)

(define-public (fund-project
        (project-id uint)
        (amount uint)
    )
    (let (
            (project-data (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
            (current-height stacks-block-height)
            (participant-data (map-get? project-participants {
                project-id: project-id,
                participant: tx-sender,
            }))
            (user-project-list (default-to { project-ids: (list) }
                (map-get? user-projects { user: tx-sender })
            ))
        )
        (asserts! (is-eq (get status project-data) "funding")
            err-project-inactive
        )
        (asserts! (< current-height (get deadline project-data))
            err-project-inactive
        )
        (asserts! (> amount u0) err-insufficient-funds)
        (asserts!
            (<= (+ (get raised-amount project-data) amount)
                (get target-amount project-data)
            )
            err-funding-complete
        )

        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

        (let (
                (new-raised (+ (get raised-amount project-data) amount))
                (energy-share (/ (* amount (get energy-capacity project-data))
                    (get target-amount project-data)
                ))
                (is-new-participant (is-none participant-data))
            )
            (map-set projects { project-id: project-id }
                (merge project-data {
                    raised-amount: new-raised,
                    participants-count: (if is-new-participant
                        (+ (get participants-count project-data) u1)
                        (get participants-count project-data)
                    ),
                    status: (if (is-eq new-raised (get target-amount project-data))
                        "funded"
                        "funding"
                    ),
                })
            )

            (map-set project-participants {
                project-id: project-id,
                participant: tx-sender,
            } {
                contribution: (+ amount (default-to u0 (get contribution participant-data))),
                energy-share: (+ energy-share
                    (default-to u0 (get energy-share participant-data))
                ),
                rewards-claimed: (default-to u0 (get rewards-claimed participant-data)),
                joined-at: (default-to current-height (get joined-at participant-data)),
            })

            (if is-new-participant
                (map-set user-projects { user: tx-sender } { project-ids: (unwrap!
                    (as-max-len?
                        (append (get project-ids user-project-list) project-id)
                        u50
                    )
                    err-not-found
                ) }
                )
                true
            )

            (ok new-raised)
        )
    )
)

(define-public (activate-project (project-id uint))
    (let ((project-data (unwrap! (map-get? projects { project-id: project-id }) err-not-found)))
        (asserts! (is-eq tx-sender (get creator project-data)) err-owner-only)
        (asserts! (is-eq (get status project-data) "funded") err-project-inactive)

        (map-set projects { project-id: project-id }
            (merge project-data { status: "active" })
        )

        (map-set project-energy-production { project-id: project-id } {
            total-produced: u0,
            last-updated: stacks-block-height,
            monthly-average: u0,
        })

        (ok true)
    )
)

(define-public (update-energy-production
        (project-id uint)
        (energy-produced uint)
    )
    (let (
            (project-data (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
            (production-data (unwrap!
                (map-get? project-energy-production { project-id: project-id })
                err-not-found
            ))
            (current-height stacks-block-height)
        )
        (asserts! (is-eq tx-sender (get creator project-data)) err-owner-only)
        (asserts! (is-eq (get status project-data) "active") err-project-inactive)

        (let (
                (new-total (+ (get total-produced production-data) energy-produced))
                (time-diff (- current-height (get last-updated production-data)))
                (new-average (if (> time-diff u0)
                    (/ (* energy-produced u144) time-diff)
                    (get monthly-average production-data)
                ))
            )
            (map-set project-energy-production { project-id: project-id } {
                total-produced: new-total,
                last-updated: current-height,
                monthly-average: new-average,
            })

            (let (
                    (reward-amount (/ (* energy-produced u1000000)
                        (get energy-capacity project-data)
                    ))
                    (rewards-pool (unwrap!
                        (map-get? project-rewards-pool { project-id: project-id })
                        err-not-found
                    ))
                )
                (map-set project-rewards-pool { project-id: project-id }
                    (merge rewards-pool { total-rewards: (+ (get total-rewards rewards-pool) reward-amount) })
                )

                (ok new-total)
            )
        )
    )
)

(define-public (claim-rewards (project-id uint))
    (let (
            (project-data (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
            (participant-data (unwrap!
                (map-get? project-participants {
                    project-id: project-id,
                    participant: tx-sender,
                })
                err-not-participant
            ))
            (rewards-pool (unwrap! (map-get? project-rewards-pool { project-id: project-id })
                err-not-found
            ))
        )
        (asserts! (is-eq (get status project-data) "active") err-project-inactive)

        (let (
                (total-contribution (get raised-amount project-data))
                (user-contribution (get contribution participant-data))
                (user-share (if (> total-contribution u0)
                    (/ (* user-contribution u1000000) total-contribution)
                    u0
                ))
                (available-rewards (- (get total-rewards rewards-pool)
                    (get distributed-rewards rewards-pool)
                ))
                (user-rewards (/ (* available-rewards user-share) u1000000))
                (claimable-rewards (- user-rewards (get rewards-claimed participant-data)))
            )
            (asserts! (> claimable-rewards u0) err-no-rewards)

            (try! (as-contract (stx-transfer? claimable-rewards tx-sender tx-sender)))

            (map-set project-participants {
                project-id: project-id,
                participant: tx-sender,
            }
                (merge participant-data { rewards-claimed: (+ (get rewards-claimed participant-data) claimable-rewards) })
            )

            (map-set project-rewards-pool { project-id: project-id }
                (merge rewards-pool { distributed-rewards: (+ (get distributed-rewards rewards-pool) claimable-rewards) })
            )

            (ok claimable-rewards)
        )
    )
)

(define-public (set-platform-fee-rate (new-rate uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= new-rate u1000) err-insufficient-funds)
        (var-set platform-fee-rate new-rate)
        (ok true)
    )
)

(define-public (finalize-project (project-id uint))
    (let (
            (project-data (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
            (current-height stacks-block-height)
        )
        (asserts! (is-eq (get status project-data) "funding")
            err-project-inactive
        )
        (asserts! (>= current-height (get deadline project-data))
            err-project-inactive
        )
        (asserts!
            (< (get raised-amount project-data) (get target-amount project-data))
            err-funding-complete
        )
        (map-set projects { project-id: project-id }
            (merge project-data { status: "failed" })
        )
        (ok true)
    )
)

(define-public (claim-refund (project-id uint))
    (let (
            (project-data (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
            (participant-data (unwrap!
                (map-get? project-participants {
                    project-id: project-id,
                    participant: tx-sender,
                })
                err-not-participant
            ))
            (refund-record (map-get? project-refunds {
                project-id: project-id,
                participant: tx-sender,
            }))
            (already-refunded (default-to false (get refunded refund-record)))
            (amount (get contribution participant-data))
        )
        (asserts! (is-eq (get status project-data) "failed") err-project-inactive)
        (asserts! (not already-refunded) err-already-claimed)
        (asserts! (> amount u0) err-no-rewards)
        (let ((recipient tx-sender))
            (try! (as-contract (stx-transfer? amount tx-sender recipient)))
        )
        (map-set project-refunds {
            project-id: project-id,
            participant: tx-sender,
        } { refunded: true }
        )
        (map-set projects { project-id: project-id }
            (merge project-data { raised-amount: (- (get raised-amount project-data) amount) })
        )
        (ok amount)
    )
)

(define-read-only (get-project (project-id uint))
    (map-get? projects { project-id: project-id })
)

(define-read-only (get-project-participant
        (project-id uint)
        (participant principal)
    )
    (map-get? project-participants {
        project-id: project-id,
        participant: participant,
    })
)

(define-read-only (get-user-projects (user principal))
    (map-get? user-projects { user: user })
)

(define-read-only (get-project-energy-stats (project-id uint))
    (map-get? project-energy-production { project-id: project-id })
)

(define-read-only (get-project-rewards-info (project-id uint))
    (map-get? project-rewards-pool { project-id: project-id })
)

(define-read-only (get-platform-stats)
    {
        total-projects: (var-get total-projects),
        next-project-id: (var-get next-project-id),
        platform-fee-rate: (var-get platform-fee-rate),
    }
)

(define-read-only (calculate-user-rewards
        (project-id uint)
        (participant principal)
    )
    (match (get-project project-id)
        project-data (match (get-project-participant project-id participant)
            participant-data (match (get-project-rewards-info project-id)
                rewards-pool (let (
                        (total-contribution (get raised-amount project-data))
                        (user-contribution (get contribution participant-data))
                        (user-share (if (> total-contribution u0)
                            (/ (* user-contribution u1000000) total-contribution)
                            u0
                        ))
                        (available-rewards (- (get total-rewards rewards-pool)
                            (get distributed-rewards rewards-pool)
                        ))
                        (user-total-rewards (/ (* (get total-rewards rewards-pool) user-share)
                            u1000000
                        ))
                        (claimable-rewards (- user-total-rewards
                            (get rewards-claimed participant-data)
                        ))
                    )
                    (ok {
                        total-rewards: user-total-rewards,
                        claimed-rewards: (get rewards-claimed participant-data),
                        claimable-rewards: claimable-rewards,
                        user-share: user-share,
                    })
                )
                err-not-found
            )
            err-not-participant
        )
        err-not-found
    )
)

(define-public (add-project-milestone
        (project-id uint)
        (description (string-ascii 200))
        (funding-percentage uint)
    )
    (let (
            (project-data (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
            (milestone-config (unwrap!
                (map-get? project-milestone-config { project-id: project-id })
                err-not-found
            ))
            (milestone-id (+ (get total-milestones milestone-config) u1))
        )
        (asserts! (is-eq tx-sender (get creator project-data)) err-owner-only)
        (asserts! (is-eq (get status project-data) "funding")
            err-project-inactive
        )
        (asserts! (> funding-percentage u0) err-invalid-milestone)
        (asserts! (<= funding-percentage u100) err-invalid-milestone)
        (map-set project-milestones {
            project-id: project-id,
            milestone-id: milestone-id,
        } {
            description: description,
            funding-percentage: funding-percentage,
            completed: false,
            completed-at: u0,
            verified-by: none,
        })
        (map-set project-milestone-config { project-id: project-id }
            (merge milestone-config {
                total-milestones: milestone-id,
                milestone-based: true,
            })
        )
        (ok milestone-id)
    )
)

(define-public (complete-milestone
        (project-id uint)
        (milestone-id uint)
    )
    (let (
            (project-data (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
            (milestone-data (unwrap!
                (map-get? project-milestones {
                    project-id: project-id,
                    milestone-id: milestone-id,
                })
                err-not-found
            ))
            (milestone-config (unwrap!
                (map-get? project-milestone-config { project-id: project-id })
                err-not-found
            ))
        )
        (asserts! (is-eq tx-sender (get creator project-data)) err-owner-only)
        (asserts!
            (or
                (is-eq (get status project-data) "active")
                (is-eq (get status project-data) "funded")
            )
            err-project-inactive
        )
        (asserts! (not (get completed milestone-data)) err-already-claimed)
        (asserts!
            (is-eq milestone-id
                (+ (get completed-milestones milestone-config) u1)
            )
            err-milestone-not-ready
        )
        (map-set project-milestones {
            project-id: project-id,
            milestone-id: milestone-id,
        }
            (merge milestone-data {
                completed: true,
                completed-at: stacks-block-height,
                verified-by: (some tx-sender),
            })
        )
        (map-set project-milestone-config { project-id: project-id }
            (merge milestone-config { completed-milestones: (+ (get completed-milestones milestone-config) u1) })
        )
        (ok true)
    )
)

(define-public (release-milestone-funds
        (project-id uint)
        (milestone-id uint)
    )
    (let (
            (project-data (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
            (milestone-data (unwrap!
                (map-get? project-milestones {
                    project-id: project-id,
                    milestone-id: milestone-id,
                })
                err-not-found
            ))
            (milestone-config (unwrap!
                (map-get? project-milestone-config { project-id: project-id })
                err-not-found
            ))
        )
        (asserts! (is-eq tx-sender (get creator project-data)) err-owner-only)
        (asserts! (get completed milestone-data) err-milestone-not-ready)
        (asserts! (get milestone-based milestone-config) err-project-inactive)
        (let (
                (release-amount (/
                    (* (get raised-amount project-data)
                        (get funding-percentage milestone-data)
                    )
                    u100
                ))
                (already-released (get released-amount milestone-config))
                (remaining-funds (- (get raised-amount project-data) already-released))
                (actual-release (if (> release-amount remaining-funds)
                    remaining-funds
                    release-amount
                ))
            )
            (asserts! (> actual-release u0) err-no-rewards)
            (try! (as-contract (stx-transfer? actual-release tx-sender (get creator project-data))))
            (map-set project-milestone-config { project-id: project-id }
                (merge milestone-config { released-amount: (+ already-released actual-release) })
            )
            (ok actual-release)
        )
    )
)

(define-read-only (get-project-milestone
        (project-id uint)
        (milestone-id uint)
    )
    (map-get? project-milestones {
        project-id: project-id,
        milestone-id: milestone-id,
    })
)

(define-read-only (get-milestone-config (project-id uint))
    (map-get? project-milestone-config { project-id: project-id })
)
