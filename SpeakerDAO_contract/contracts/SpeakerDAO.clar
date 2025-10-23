;; title: SpeakerDAO
;; version: 1.0.0
;; summary: Conference programming protocol with audience participation
;; description: A DAO for managing conference talks, speaker proposals, and audience voting

;; traits
;;

;; token definitions
;;

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-proposal (err u104))
(define-constant err-already-voted (err u105))
(define-constant err-voting-closed (err u106))
(define-constant err-insufficient-reputation (err u107))

;; Proposal status constants
(define-constant status-proposed u1)
(define-constant status-active u2)
(define-constant status-approved u3)
(define-constant status-rejected u4)
(define-constant status-completed u5)

;; Minimum reputation to propose
(define-constant min-reputation-to-propose u10)

;; data vars
;;
(define-data-var proposal-count uint u0)
(define-data-var voting-period uint u1440) ;; blocks (~10 days)

;; data maps
;;

;; Speaker profiles
(define-map speakers
    principal
    {
        reputation: uint,
        total-talks: uint,
        joined-at: uint
    }
)

;; Talk proposals
(define-map proposals
    uint ;; proposal-id
    {
        proposer: principal,
        title: (string-ascii 100),
        description: (string-utf8 500),
        duration: uint, ;; in minutes
        status: uint,
        votes-for: uint,
        votes-against: uint,
        created-at: uint,
        voting-ends-at: uint
    }
)

;; Track votes per proposal per voter
(define-map votes
    {proposal-id: uint, voter: principal}
    {vote: bool, voted-at: uint}
)

;; Track audience participation/attendance
(define-map attendance
    {proposal-id: uint, attendee: principal}
    {attended: bool, rating: (optional uint), feedback: (optional (string-utf8 200))}
)

;; public functions
;;

;; Register as a speaker
(define-public (register-speaker)
    (let ((caller tx-sender))
        (match (map-get? speakers caller)
            existing (err err-already-exists)
            (begin
                (map-set speakers caller {
                    reputation: u0,
                    total-talks: u0,
                    joined-at: stacks-block-height
                })
                (ok true)
            )
        )
    )
)

;; Submit a talk proposal
(define-public (propose-talk (title (string-ascii 100)) (description (string-utf8 500)) (duration uint))
    (let
        (
            (caller tx-sender)
            (speaker-data (unwrap! (map-get? speakers caller) (err err-unauthorized)))
            (new-proposal-id (+ (var-get proposal-count) u1))
        )
        ;; Check if speaker has minimum reputation (or allow first-timers with 0)
        (asserts! (or (is-eq (get reputation speaker-data) u0)
                     (>= (get reputation speaker-data) min-reputation-to-propose))
                  (err err-insufficient-reputation))

        ;; Create proposal
        (map-set proposals new-proposal-id {
            proposer: caller,
            title: title,
            description: description,
            duration: duration,
            status: status-active,
            votes-for: u0,
            votes-against: u0,
            created-at: stacks-block-height,
            voting-ends-at: (+ stacks-block-height (var-get voting-period))
        })

        (var-set proposal-count new-proposal-id)
        (ok new-proposal-id)
    )
)

;; Vote on a talk proposal
(define-public (vote-on-proposal (proposal-id uint) (vote-for bool))
    (let
        (
            (caller tx-sender)
            (proposal (unwrap! (map-get? proposals proposal-id) (err err-not-found)))
        )
        ;; Check if already voted
        (asserts! (is-none (map-get? votes {proposal-id: proposal-id, voter: caller}))
                  (err err-already-voted))

        ;; Check if voting is still open
        (asserts! (< stacks-block-height (get voting-ends-at proposal))
                  (err err-voting-closed))

        ;; Check if proposal is active
        (asserts! (is-eq (get status proposal) status-active)
                  (err err-invalid-proposal))

        ;; Record vote
        (map-set votes
            {proposal-id: proposal-id, voter: caller}
            {vote: vote-for, voted-at: stacks-block-height}
        )

        ;; Update proposal vote count
        (if vote-for
            (map-set proposals proposal-id
                (merge proposal {votes-for: (+ (get votes-for proposal) u1)}))
            (map-set proposals proposal-id
                (merge proposal {votes-against: (+ (get votes-against proposal) u1)}))
        )

        (ok true)
    )
)

;; Finalize proposal after voting period
(define-public (finalize-proposal (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) (err err-not-found)))
            (proposer (get proposer proposal))
        )
        ;; Check if voting period has ended
        (asserts! (>= stacks-block-height (get voting-ends-at proposal))
                  (err err-voting-closed))

        ;; Check if proposal is still active
        (asserts! (is-eq (get status proposal) status-active)
                  (err err-invalid-proposal))

        ;; Determine outcome
        (if (> (get votes-for proposal) (get votes-against proposal))
            (begin
                (map-set proposals proposal-id
                    (merge proposal {status: status-approved}))
                ;; Award reputation to proposer
                (match (map-get? speakers proposer)
                    speaker-data (map-set speakers proposer
                        (merge speaker-data {reputation: (+ (get reputation speaker-data) u5)}))
                    false
                )
                (ok {approved: true, votes-for: (get votes-for proposal), votes-against: (get votes-against proposal)})
            )
            (begin
                (map-set proposals proposal-id
                    (merge proposal {status: status-rejected}))
                (ok {approved: false, votes-for: (get votes-for proposal), votes-against: (get votes-against proposal)})
            )
        )
    )
)

;; Mark attendance for a talk
(define-public (mark-attendance (proposal-id uint))
    (let
        (
            (caller tx-sender)
            (proposal (unwrap! (map-get? proposals proposal-id) (err err-not-found)))
        )
        ;; Check if proposal is approved
        (asserts! (is-eq (get status proposal) status-approved)
                  (err err-invalid-proposal))

        ;; Record attendance
        (map-set attendance
            {proposal-id: proposal-id, attendee: caller}
            {attended: true, rating: none, feedback: none}
        )

        (ok true)
    )
)

;; Submit feedback and rating for a completed talk
(define-public (submit-feedback (proposal-id uint) (rating uint) (feedback (string-utf8 200)))
    (let
        (
            (caller tx-sender)
            (proposal (unwrap! (map-get? proposals proposal-id) (err err-not-found)))
            (proposer (get proposer proposal))
            (existing-attendance (unwrap! (map-get? attendance {proposal-id: proposal-id, attendee: caller})
                                         (err err-unauthorized)))
        )
        ;; Check if user attended
        (asserts! (get attended existing-attendance) (err err-unauthorized))

        ;; Validate rating (1-5 scale)
        (asserts! (and (>= rating u1) (<= rating u5)) (err err-invalid-proposal))

        ;; Update attendance with feedback
        (map-set attendance
            {proposal-id: proposal-id, attendee: caller}
            {attended: true, rating: (some rating), feedback: (some feedback)}
        )

        ;; Award reputation to speaker based on rating
        (match (map-get? speakers proposer)
            speaker-data (begin
                (map-set speakers proposer
                    (merge speaker-data {
                        reputation: (+ (get reputation speaker-data) rating),
                        total-talks: (+ (get total-talks speaker-data) u1)
                    }))
                (ok true)
            )
            (ok false)
        )
    )
)

;; Mark proposal as completed (speaker or contract owner only)
(define-public (complete-talk (proposal-id uint))
    (let
        (
            (caller tx-sender)
            (proposal (unwrap! (map-get? proposals proposal-id) (err err-not-found)))
        )
        ;; Check authorization
        (asserts! (or (is-eq caller (get proposer proposal))
                     (is-eq caller contract-owner))
                  (err err-unauthorized))

        ;; Check if proposal is approved
        (asserts! (is-eq (get status proposal) status-approved)
                  (err err-invalid-proposal))

        ;; Mark as completed
        (map-set proposals proposal-id
            (merge proposal {status: status-completed}))

        (ok true)
    )
)

;; read only functions
;;

;; Get speaker profile
(define-read-only (get-speaker (speaker principal))
    (ok (map-get? speakers speaker))
)

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (ok (map-get? proposals proposal-id))
)

;; Get vote by voter for a proposal
(define-read-only (get-vote (proposal-id uint) (voter principal))
    (ok (map-get? votes {proposal-id: proposal-id, voter: voter}))
)

;; Get attendance record
(define-read-only (get-attendance (proposal-id uint) (attendee principal))
    (ok (map-get? attendance {proposal-id: proposal-id, attendee: attendee}))
)

;; Get total number of proposals
(define-read-only (get-proposal-count)
    (ok (var-get proposal-count))
)

;; Get voting period
(define-read-only (get-voting-period)
    (ok (var-get voting-period))
)

;; Check if address has voted on a proposal
(define-read-only (has-voted (proposal-id uint) (voter principal))
    (ok (is-some (map-get? votes {proposal-id: proposal-id, voter: voter})))
)

;; private functions
;;

;; Admin function to update voting period (contract owner only)
(define-public (set-voting-period (new-period uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set voting-period new-period)
        (ok true)
    )
)
