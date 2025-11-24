;; title: FreelancePay
;; version: 1.0.0
;; summary: Escrow system for freelancer payments with milestone-based fund release
;; description: A smart contract that holds funds in escrow and releases them based on
;; project milestones that require confirmation from both the client and freelancer.

;; traits
;;

;; token definitions
;;

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-insufficient-funds (err u105))
(define-constant err-milestone-not-found (err u106))
(define-constant err-already-confirmed (err u107))
(define-constant err-not-confirmed (err u108))
(define-constant err-project-not-active (err u109))
(define-constant err-invalid-milestone (err u110))

;; Project status constants
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-COMPLETED u2)
(define-constant STATUS-CANCELLED u3)
(define-constant STATUS-DISPUTED u4)

;; data vars
(define-data-var project-nonce uint u0)

;; data maps

;; Project information
(define-map projects
  { project-id: uint }
  {
    client: principal,
    freelancer: principal,
    total-amount: uint,
    released-amount: uint,
    milestone-count: uint,
    status: uint,
    created-at: uint
  }
)

;; Milestone information
(define-map milestones
  { project-id: uint, milestone-id: uint }
  {
    amount: uint,
    description: (string-ascii 256),
    client-confirmed: bool,
    freelancer-confirmed: bool,
    released: bool
  }
)

;; Track user's projects (as client or freelancer)
(define-map user-projects
  { user: principal, project-id: uint }
  { role: (string-ascii 10) }
)

;; public functions

;; Create a new project with escrow
(define-public (create-project (freelancer principal) (total-amount uint))
  (let
    (
      (project-id (var-get project-nonce))
      (client tx-sender)
    )
    ;; Validate inputs
    (asserts! (> total-amount u0) err-invalid-amount)
    (asserts! (not (is-eq client freelancer)) err-unauthorized)

    ;; Transfer funds to contract
    (try! (stx-transfer? total-amount client (as-contract tx-sender)))

    ;; Create project
    (map-set projects
      { project-id: project-id }
      {
        client: client,
        freelancer: freelancer,
        total-amount: total-amount,
        released-amount: u0,
        milestone-count: u0,
        status: STATUS-ACTIVE,
        created-at: stacks-block-height
      }
    )

    ;; Track user projects
    (map-set user-projects
      { user: client, project-id: project-id }
      { role: "client" }
    )
    (map-set user-projects
      { user: freelancer, project-id: project-id }
      { role: "freelancer" }
    )

    ;; Increment nonce
    (var-set project-nonce (+ project-id u1))

    (ok project-id)
  )
)

;; Add a milestone to a project (client only)
(define-public (add-milestone (project-id uint) (amount uint) (description (string-ascii 256)))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (current-milestone-count (get milestone-count project))
      (current-released (get released-amount project))
    )
    ;; Validate caller is client
    (asserts! (is-eq tx-sender (get client project)) err-unauthorized)
    ;; Validate project is active
    (asserts! (is-eq (get status project) STATUS-ACTIVE) err-project-not-active)
    ;; Validate amount
    (asserts! (> amount u0) err-invalid-amount)
    ;; Validate total milestones don't exceed project amount
    (asserts! (<= (+ current-released amount) (get total-amount project)) err-invalid-amount)

    ;; Create milestone
    (map-set milestones
      { project-id: project-id, milestone-id: current-milestone-count }
      {
        amount: amount,
        description: description,
        client-confirmed: false,
        freelancer-confirmed: false,
        released: false
      }
    )

    ;; Update project milestone count
    (map-set projects
      { project-id: project-id }
      (merge project { milestone-count: (+ current-milestone-count u1) })
    )

    (ok current-milestone-count)
  )
)

;; Confirm milestone completion (can be called by client or freelancer)
(define-public (confirm-milestone (project-id uint) (milestone-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (milestone (unwrap! (map-get? milestones { project-id: project-id, milestone-id: milestone-id }) err-milestone-not-found))
      (caller tx-sender)
      (is-client (is-eq caller (get client project)))
      (is-freelancer (is-eq caller (get freelancer project)))
    )
    ;; Validate caller is either client or freelancer
    (asserts! (or is-client is-freelancer) err-unauthorized)
    ;; Validate project is active
    (asserts! (is-eq (get status project) STATUS-ACTIVE) err-project-not-active)
    ;; Validate milestone not already released
    (asserts! (not (get released milestone)) err-already-confirmed)

    ;; Update confirmation based on caller
    (if is-client
      (begin
        (asserts! (not (get client-confirmed milestone)) err-already-confirmed)
        (map-set milestones
          { project-id: project-id, milestone-id: milestone-id }
          (merge milestone { client-confirmed: true })
        )
      )
      (begin
        (asserts! (not (get freelancer-confirmed milestone)) err-already-confirmed)
        (map-set milestones
          { project-id: project-id, milestone-id: milestone-id }
          (merge milestone { freelancer-confirmed: true })
        )
      )
    )

    (ok true)
  )
)

;; Release milestone funds (requires both confirmations)
(define-public (release-milestone (project-id uint) (milestone-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (milestone (unwrap! (map-get? milestones { project-id: project-id, milestone-id: milestone-id }) err-milestone-not-found))
      (freelancer (get freelancer project))
      (amount (get amount milestone))
    )
    ;; Validate project is active
    (asserts! (is-eq (get status project) STATUS-ACTIVE) err-project-not-active)
    ;; Validate milestone not already released
    (asserts! (not (get released milestone)) err-already-confirmed)
    ;; Validate both parties confirmed
    (asserts! (get client-confirmed milestone) err-not-confirmed)
    (asserts! (get freelancer-confirmed milestone) err-not-confirmed)

    ;; Transfer funds to freelancer
    (try! (as-contract (stx-transfer? amount tx-sender freelancer)))

    ;; Update milestone as released
    (map-set milestones
      { project-id: project-id, milestone-id: milestone-id }
      (merge milestone { released: true })
    )

    ;; Update project released amount
    (map-set projects
      { project-id: project-id }
      (merge project { released-amount: (+ (get released-amount project) amount) })
    )

    (ok true)
  )
)

;; Cancel project and refund remaining funds to client
(define-public (cancel-project (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (client (get client project))
      (remaining-amount (- (get total-amount project) (get released-amount project)))
    )
    ;; Only client can cancel
    (asserts! (is-eq tx-sender client) err-unauthorized)
    ;; Validate project is active
    (asserts! (is-eq (get status project) STATUS-ACTIVE) err-project-not-active)

    ;; Refund remaining funds to client
    (if (> remaining-amount u0)
      (try! (as-contract (stx-transfer? remaining-amount tx-sender client)))
      true
    )

    ;; Update project status
    (map-set projects
      { project-id: project-id }
      (merge project { status: STATUS-CANCELLED })
    )

    (ok true)
  )
)

;; Mark project as completed (when all funds released)
(define-public (complete-project (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
    )
    ;; Either party can mark complete
    (asserts! (or (is-eq tx-sender (get client project)) (is-eq tx-sender (get freelancer project))) err-unauthorized)
    ;; Validate project is active
    (asserts! (is-eq (get status project) STATUS-ACTIVE) err-project-not-active)
    ;; Validate all funds released
    (asserts! (is-eq (get released-amount project) (get total-amount project)) err-insufficient-funds)

    ;; Update project status
    (map-set projects
      { project-id: project-id }
      (merge project { status: STATUS-COMPLETED })
    )

    (ok true)
  )
)

;; Raise a dispute (either party)
(define-public (raise-dispute (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
    )
    ;; Either party can raise dispute
    (asserts! (or (is-eq tx-sender (get client project)) (is-eq tx-sender (get freelancer project))) err-unauthorized)
    ;; Validate project is active
    (asserts! (is-eq (get status project) STATUS-ACTIVE) err-project-not-active)

    ;; Update project status to disputed
    (map-set projects
      { project-id: project-id }
      (merge project { status: STATUS-DISPUTED })
    )

    (ok true)
  )
)

;; Resolve dispute (contract owner only) - can distribute remaining funds
(define-public (resolve-dispute (project-id uint) (client-refund uint) (freelancer-payment uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (remaining-amount (- (get total-amount project) (get released-amount project)))
      (client (get client project))
      (freelancer (get freelancer project))
    )
    ;; Only contract owner can resolve disputes
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    ;; Validate project is disputed
    (asserts! (is-eq (get status project) STATUS-DISPUTED) err-project-not-active)
    ;; Validate amounts don't exceed remaining
    (asserts! (is-eq (+ client-refund freelancer-payment) remaining-amount) err-invalid-amount)

    ;; Refund to client
    (if (> client-refund u0)
      (try! (as-contract (stx-transfer? client-refund tx-sender client)))
      true
    )

    ;; Pay freelancer
    (if (> freelancer-payment u0)
      (try! (as-contract (stx-transfer? freelancer-payment tx-sender freelancer)))
      true
    )

    ;; Update project
    (map-set projects
      { project-id: project-id }
      (merge project {
        status: STATUS-COMPLETED,
        released-amount: (get total-amount project)
      })
    )

    (ok true)
  )
)

;; read only functions

;; Get project details
(define-read-only (get-project (project-id uint))
  (map-get? projects { project-id: project-id })
)

;; Get milestone details
(define-read-only (get-milestone (project-id uint) (milestone-id uint))
  (map-get? milestones { project-id: project-id, milestone-id: milestone-id })
)

;; Get current project count
(define-read-only (get-project-count)
  (var-get project-nonce)
)

;; Check if milestone is ready for release
(define-read-only (is-milestone-ready (project-id uint) (milestone-id uint))
  (match (map-get? milestones { project-id: project-id, milestone-id: milestone-id })
    milestone (and
      (get client-confirmed milestone)
      (get freelancer-confirmed milestone)
      (not (get released milestone))
    )
    false
  )
)

;; Get remaining escrow balance for a project
(define-read-only (get-escrow-balance (project-id uint))
  (match (map-get? projects { project-id: project-id })
    project (ok (- (get total-amount project) (get released-amount project)))
    err-not-found
  )
)

;; Check user role in project
(define-read-only (get-user-role (user principal) (project-id uint))
  (map-get? user-projects { user: user, project-id: project-id })
)

;; private functions
;;
