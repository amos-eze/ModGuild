;; title: ModGuild
;; version: 1.0.0
;; summary: Player-driven mod and event governance with community voting on gameplay parameters and participation mechanics
;; description: ModGuild is a decentralized governance system enabling guild members to propose, vote on, and
;;              execute changes to gameplay parameters, community events, and mod approvals on the Stacks blockchain.

;; ============================================================
;; CONSTANTS
;; ============================================================

;; Contract deployer (captured at deploy time)
(define-constant CONTRACT-OWNER tx-sender)

;; Error codes
(define-constant ERR-NOT-AUTHORIZED            (err u100))
(define-constant ERR-ALREADY-MEMBER            (err u101))
(define-constant ERR-NOT-MEMBER                (err u102))
(define-constant ERR-PROPOSAL-NOT-FOUND        (err u103))
(define-constant ERR-ALREADY-VOTED             (err u104))
(define-constant ERR-VOTING-CLOSED             (err u105))
(define-constant ERR-VOTING-OPEN               (err u106))
(define-constant ERR-PROPOSAL-FAILED           (err u107))
(define-constant ERR-PROPOSAL-ALREADY-EXECUTED (err u108))
(define-constant ERR-INVALID-PARAMETER         (err u109))
(define-constant ERR-EVENT-NOT-FOUND           (err u110))
(define-constant ERR-MOD-NOT-FOUND             (err u111))
(define-constant ERR-INVALID-INPUT             (err u112))
(define-constant ERR-EVENT-NOT-ACTIVE          (err u113))
(define-constant ERR-ALREADY-REGISTERED        (err u114))
(define-constant ERR-MOD-ALREADY-VOTED         (err u115))
(define-constant ERR-ALREADY-COMPLETED         (err u116))

;; Proposal types
(define-constant PROPOSAL-TYPE-PARAMETER u1)   ;; Governance vote to change a gameplay parameter
(define-constant PROPOSAL-TYPE-EVENT     u2)   ;; Governance vote to authorise creating a new event
(define-constant PROPOSAL-TYPE-MOD       u3)   ;; Governance vote to approve a submitted mod

;; Proposal lifecycle statuses
(define-constant STATUS-ACTIVE   u1)
(define-constant STATUS-PASSED   u2)
(define-constant STATUS-FAILED   u3)
(define-constant STATUS-EXECUTED u4)

;; Governance thresholds
(define-constant VOTING-DURATION  u1440)   ;; ~10 days at 144 blocks/day
(define-constant QUORUM-THRESHOLD u10)     ;; minimum total votes for a valid result
(define-constant PASS-THRESHOLD   u60)     ;; 60 % yes votes required to pass

;; Membership fee (microSTX - 1 STX)
(define-constant MEMBERSHIP-FEE u1000000)

;; ============================================================
;; DATA VARS
;; ============================================================

(define-data-var proposal-counter uint u0)
(define-data-var event-counter     uint u0)
(define-data-var mod-counter       uint u0)
(define-data-var member-count      uint u0)
(define-data-var treasury-balance  uint u0)

;; ============================================================
;; DATA MAPS
;; ============================================================

;; Guild membership registry
(define-map members
  { member: principal }
  {
    joined-at:            uint,
    reputation:           uint,
    proposals-created:    uint,
    votes-cast:           uint,
    events-participated:  uint
  }
)

;; Governance proposals (covers parameter changes, event approvals, and mod approvals)
(define-map proposals
  { proposal-id: uint }
  {
    proposer:        principal,
    proposal-type:   uint,
    title:           (string-ascii 64),
    description:     (string-utf8 256),
    parameter-key:   (string-ascii 32),   ;; parameter name for TYPE-PARAMETER; "event" or "mod-approval" otherwise
    parameter-value: uint,                 ;; new value for TYPE-PARAMETER; mod-id for TYPE-MOD; 0 for TYPE-EVENT
    yes-votes:       uint,
    no-votes:        uint,
    status:          uint,
    created-at:      uint,
    voting-ends-at:  uint,
    executed-at:     uint
  }
)

;; One vote record per member per proposal (prevents double voting)
(define-map proposal-votes
  { proposal-id: uint, voter: principal }
  { voted-yes: bool }
)

;; Governance-controlled gameplay parameters (key -> value)
(define-map gameplay-parameters
  { param-key: (string-ascii 32) }
  {
    value:                uint,
    last-updated:         uint,
    updated-by-proposal:  uint
  }
)

;; Community events (require an executed TYPE-EVENT proposal)
(define-map events
  { event-id: uint }
  {
    creator:               principal,
    title:                 (string-ascii 64),
    description:           (string-utf8 256),
    start-block:           uint,
    end-block:             uint,
    max-participants:      uint,
    participant-count:     uint,
    reward-per-participant: uint,
    is-active:             bool,
    proposal-id:           uint
  }
)

;; Per-event participation records
(define-map event-registrations
  { event-id: uint, participant: principal }
  { registered-at: uint, completed: bool }
)

;; Mod submissions awaiting community review
(define-map mods
  { mod-id: uint }
  {
    submitter:    principal,
    title:        (string-ascii 64),
    description:  (string-utf8 256),
    version:      (string-ascii 16),
    yes-votes:    uint,
    no-votes:     uint,
    is-approved:  bool,
    submitted-at: uint,
    proposal-id:  uint     ;; set to the formal approval proposal-id once executed
  }
)

;; Informal per-member per-mod vote (community signal before formal proposal)
(define-map mod-votes
  { mod-id: uint, voter: principal }
  { voted-yes: bool }
)

;; ============================================================
;; PRIVATE HELPERS
;; ============================================================

(define-private (is-member (addr principal))
  (is-some (map-get? members { member: addr }))
)

(define-private (is-voting-open (proposal-id uint))
  (match (map-get? proposals { proposal-id: proposal-id })
    proposal (and
      (is-eq (get status proposal) STATUS-ACTIVE)
      (<= stacks-block-height (get voting-ends-at proposal))
    )
    false
  )
)

(define-private (calculate-pass-percentage (yes-votes uint) (total-votes uint))
  (if (is-eq total-votes u0)
    u0
    (/ (* yes-votes u100) total-votes)
  )
)

(define-private (increment-member-proposals (addr principal))
  (match (map-get? members { member: addr })
    data (map-set members { member: addr }
      (merge data { proposals-created: (+ (get proposals-created data) u1) })
    )
    false
  )
)

(define-private (increment-member-votes (addr principal))
  (match (map-get? members { member: addr })
    data (map-set members { member: addr }
      (merge data { votes-cast: (+ (get votes-cast data) u1) })
    )
    false
  )
)

(define-private (add-reputation (addr principal) (amount uint))
  (match (map-get? members { member: addr })
    data (map-set members { member: addr }
      (merge data { reputation: (+ (get reputation data) amount) })
    )
    false
  )
)

;; ============================================================
;; PUBLIC FUNCTIONS - MEMBERSHIP
;; ============================================================

;; Join the ModGuild by paying a one-time membership fee in STX.
(define-public (join-guild)
  (let ((caller tx-sender))
    (asserts! (not (is-member caller)) ERR-ALREADY-MEMBER)
    (try! (stx-transfer? MEMBERSHIP-FEE caller (as-contract tx-sender)))
    (map-set members
      { member: caller }
      {
        joined-at:           stacks-block-height,
        reputation:          u10,
        proposals-created:   u0,
        votes-cast:          u0,
        events-participated: u0
      }
    )
    (var-set member-count     (+ (var-get member-count)     u1))
    (var-set treasury-balance (+ (var-get treasury-balance) MEMBERSHIP-FEE))
    (ok true)
  )
)

;; Voluntarily leave the guild.  Membership fee is non-refundable.
(define-public (leave-guild)
  (let ((caller tx-sender))
    (asserts! (is-member caller) ERR-NOT-MEMBER)
    (map-delete members { member: caller })
    (var-set member-count (- (var-get member-count) u1))
    (ok true)
  )
)

;; ============================================================
;; PUBLIC FUNCTIONS - GOVERNANCE PROPOSALS
;; ============================================================

;; Propose a change to a named gameplay parameter.
;; parameter-key  : short identifier for the parameter (e.g. "spawn-rate", "xp-multiplier")
;; parameter-value: new desired value (uint, interpretation left to off-chain game logic)
(define-public (create-parameter-proposal
    (title           (string-ascii 64))
    (description     (string-utf8 256))
    (parameter-key   (string-ascii 32))
    (parameter-value uint)
  )
  (let (
    (caller      tx-sender)
    (proposal-id (+ (var-get proposal-counter) u1))
  )
    (asserts! (is-member caller)           ERR-NOT-MEMBER)
    (asserts! (> (len title)         u0)   ERR-INVALID-INPUT)
    (asserts! (> (len parameter-key) u0)   ERR-INVALID-INPUT)
    (var-set proposal-counter proposal-id)
    (map-set proposals { proposal-id: proposal-id }
      {
        proposer:        caller,
        proposal-type:   PROPOSAL-TYPE-PARAMETER,
        title:           title,
        description:     description,
        parameter-key:   parameter-key,
        parameter-value: parameter-value,
        yes-votes:       u0,
        no-votes:        u0,
        status:          STATUS-ACTIVE,
        created-at:      stacks-block-height,
        voting-ends-at:  (+ stacks-block-height VOTING-DURATION),
        executed-at:     u0
      }
    )
    (increment-member-proposals caller)
    (add-reputation caller u5)
    (ok proposal-id)
  )
)

;; Propose the creation of a new community event.
;; After this proposal is executed, any member may call create-event to instantiate it.
(define-public (create-event-proposal
    (title       (string-ascii 64))
    (description (string-utf8 256))
  )
  (let (
    (caller      tx-sender)
    (proposal-id (+ (var-get proposal-counter) u1))
  )
    (asserts! (is-member caller)     ERR-NOT-MEMBER)
    (asserts! (> (len title) u0)     ERR-INVALID-INPUT)
    (var-set proposal-counter proposal-id)
    (map-set proposals { proposal-id: proposal-id }
      {
        proposer:        caller,
        proposal-type:   PROPOSAL-TYPE-EVENT,
        title:           title,
        description:     description,
        parameter-key:   "event",
        parameter-value: u0,
        yes-votes:       u0,
        no-votes:        u0,
        status:          STATUS-ACTIVE,
        created-at:      stacks-block-height,
        voting-ends-at:  (+ stacks-block-height VOTING-DURATION),
        executed-at:     u0
      }
    )
    (increment-member-proposals caller)
    (add-reputation caller u5)
    (ok proposal-id)
  )
)

;; Propose the formal on-chain approval of a previously submitted mod (by mod-id).
(define-public (create-mod-proposal
    (title       (string-ascii 64))
    (description (string-utf8 256))
    (mod-id      uint)
  )
  (let (
    (caller      tx-sender)
    (proposal-id (+ (var-get proposal-counter) u1))
  )
    (asserts! (is-member caller)                               ERR-NOT-MEMBER)
    (asserts! (> (len title) u0)                               ERR-INVALID-INPUT)
    (asserts! (is-some (map-get? mods { mod-id: mod-id }))     ERR-MOD-NOT-FOUND)
    (var-set proposal-counter proposal-id)
    (map-set proposals { proposal-id: proposal-id }
      {
        proposer:        caller,
        proposal-type:   PROPOSAL-TYPE-MOD,
        title:           title,
        description:     description,
        parameter-key:   "mod-approval",
        parameter-value: mod-id,
        yes-votes:       u0,
        no-votes:        u0,
        status:          STATUS-ACTIVE,
        created-at:      stacks-block-height,
        voting-ends-at:  (+ stacks-block-height VOTING-DURATION),
        executed-at:     u0
      }
    )
    (increment-member-proposals caller)
    (add-reputation caller u5)
    (ok proposal-id)
  )
)

;; Cast a yes or no vote on an active proposal.
(define-public (vote-on-proposal (proposal-id uint) (vote-yes bool))
  (let (
    (caller   tx-sender)
    (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR-PROPOSAL-NOT-FOUND))
  )
    (asserts! (is-member caller)                                                                          ERR-NOT-MEMBER)
    (asserts! (is-voting-open proposal-id)                                                                ERR-VOTING-CLOSED)
    (asserts! (is-none (map-get? proposal-votes { proposal-id: proposal-id, voter: caller }))             ERR-ALREADY-VOTED)
    (map-set proposal-votes { proposal-id: proposal-id, voter: caller } { voted-yes: vote-yes })
    (if vote-yes
      (map-set proposals { proposal-id: proposal-id }
        (merge proposal { yes-votes: (+ (get yes-votes proposal) u1) })
      )
      (map-set proposals { proposal-id: proposal-id }
        (merge proposal { no-votes: (+ (get no-votes proposal) u1) })
      )
    )
    (increment-member-votes caller)
    (add-reputation caller u2)
    (ok true)
  )
)

;; Resolve a proposal after its voting window has closed.
;; Anyone may call this; the result is deterministic.
(define-public (finalize-proposal (proposal-id uint))
  (let (
    (proposal    (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR-PROPOSAL-NOT-FOUND))
    (total-votes (+ (get yes-votes proposal) (get no-votes proposal)))
    (pass-pct    (calculate-pass-percentage (get yes-votes proposal) total-votes))
  )
    (asserts! (is-eq (get status proposal) STATUS-ACTIVE) ERR-VOTING-CLOSED)
    (asserts! (> stacks-block-height (get voting-ends-at proposal)) ERR-VOTING-OPEN)
    (if (and (>= total-votes QUORUM-THRESHOLD) (>= pass-pct PASS-THRESHOLD))
      (map-set proposals { proposal-id: proposal-id }
        (merge proposal { status: STATUS-PASSED })
      )
      (map-set proposals { proposal-id: proposal-id }
        (merge proposal { status: STATUS-FAILED })
      )
    )
    (ok true)
  )
)

;; Execute a passed proposal, applying its effect on-chain.
;;   TYPE-PARAMETER -> updates the named gameplay-parameter map entry
;;   TYPE-MOD       -> marks the mod as approved and records the proposal reference
;;   TYPE-EVENT     -> marks the proposal executed so create-event can proceed
(define-public (execute-proposal (proposal-id uint))
  (let (
    (caller   tx-sender)
    (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR-PROPOSAL-NOT-FOUND))
  )
    (asserts! (is-member caller)                              ERR-NOT-MEMBER)
    (asserts! (is-eq (get status proposal) STATUS-PASSED)     ERR-PROPOSAL-FAILED)
    (if (is-eq (get proposal-type proposal) PROPOSAL-TYPE-PARAMETER)
      ;; Update the governed gameplay parameter
      (begin
        (map-set gameplay-parameters { param-key: (get parameter-key proposal) }
          {
            value:               (get parameter-value proposal),
            last-updated:        stacks-block-height,
            updated-by-proposal: proposal-id
          }
        )
        (map-set proposals { proposal-id: proposal-id }
          (merge proposal { status: STATUS-EXECUTED, executed-at: stacks-block-height })
        )
        (add-reputation caller u10)
        (ok true)
      )
      (if (is-eq (get proposal-type proposal) PROPOSAL-TYPE-MOD)
        ;; Approve the referenced mod submission
        (let (
          (mod-id   (get parameter-value proposal))
          (mod-data (unwrap! (map-get? mods { mod-id: mod-id }) ERR-MOD-NOT-FOUND))
        )
          (map-set mods { mod-id: mod-id }
            (merge mod-data { is-approved: true, proposal-id: proposal-id })
          )
          (map-set proposals { proposal-id: proposal-id }
            (merge proposal { status: STATUS-EXECUTED, executed-at: stacks-block-height })
          )
          (add-reputation (get submitter mod-data) u20)
          (add-reputation caller u10)
          (ok true)
        )
        ;; TYPE-EVENT: mark executed so create-event can reference it
        (begin
          (map-set proposals { proposal-id: proposal-id }
            (merge proposal { status: STATUS-EXECUTED, executed-at: stacks-block-height })
          )
          (add-reputation caller u10)
          (ok true)
        )
      )
    )
  )
)

;; ============================================================
;; PUBLIC FUNCTIONS - EVENTS
;; ============================================================

;; Instantiate a community event backed by an executed TYPE-EVENT proposal.
;; start-block           : block at which participation opens
;; duration-blocks       : length of the event window in blocks
;; max-participants      : hard cap on registrations
;; reward-per-participant: informational reward amount (uint, off-chain fulfilment)
(define-public (create-event
    (title                  (string-ascii 64))
    (description            (string-utf8 256))
    (start-block            uint)
    (duration-blocks        uint)
    (max-participants       uint)
    (reward-per-participant uint)
    (proposal-id            uint)
  )
  (let (
    (caller   tx-sender)
    (event-id (+ (var-get event-counter) u1))
    (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR-PROPOSAL-NOT-FOUND))
  )
    (asserts! (is-member caller)                                        ERR-NOT-MEMBER)
    (asserts! (is-eq (get status proposal) STATUS-EXECUTED)             ERR-PROPOSAL-FAILED)
    (asserts! (is-eq (get proposal-type proposal) PROPOSAL-TYPE-EVENT)  ERR-INVALID-PARAMETER)
    (asserts! (> (len title)       u0)                                  ERR-INVALID-INPUT)
    (asserts! (> max-participants  u0)                                  ERR-INVALID-INPUT)
    (asserts! (> duration-blocks   u0)                                  ERR-INVALID-INPUT)
    (var-set event-counter event-id)
    (map-set events { event-id: event-id }
      {
        creator:               caller,
        title:                 title,
        description:           description,
        start-block:           start-block,
        end-block:             (+ start-block duration-blocks),
        max-participants:      max-participants,
        participant-count:     u0,
        reward-per-participant: reward-per-participant,
        is-active:             true,
        proposal-id:           proposal-id
      }
    )
    (add-reputation caller u15)
    (ok event-id)
  )
)

;; Register the caller for an active event.
(define-public (register-for-event (event-id uint))
  (let (
    (caller tx-sender)
    (event  (unwrap! (map-get? events { event-id: event-id }) ERR-EVENT-NOT-FOUND))
  )
    (asserts! (is-member caller)                                                                                  ERR-NOT-MEMBER)
    (asserts! (get is-active event)                                                                               ERR-EVENT-NOT-ACTIVE)
    (asserts! (<= stacks-block-height (get end-block event))                                                             ERR-EVENT-NOT-ACTIVE)
    (asserts! (< (get participant-count event) (get max-participants event))                                       ERR-INVALID-INPUT)
    (asserts! (is-none (map-get? event-registrations { event-id: event-id, participant: caller }))                ERR-ALREADY-REGISTERED)
    (map-set event-registrations { event-id: event-id, participant: caller }
      { registered-at: stacks-block-height, completed: false }
    )
    (map-set events { event-id: event-id }
      (merge event { participant-count: (+ (get participant-count event) u1) })
    )
    (ok true)
  )
)

;; Mark a registered participant's attendance as completed (event creator only).
;; This awards reputation and increments their participation counter.
(define-public (complete-event-participation (event-id uint) (participant principal))
  (let (
    (caller       tx-sender)
    (event        (unwrap! (map-get? events { event-id: event-id }) ERR-EVENT-NOT-FOUND))
    (registration (unwrap! (map-get? event-registrations { event-id: event-id, participant: participant }) ERR-INVALID-INPUT))
  )
    (asserts! (is-eq caller (get creator event))    ERR-NOT-AUTHORIZED)
    (asserts! (not (get completed registration))    ERR-ALREADY-COMPLETED)
    (map-set event-registrations { event-id: event-id, participant: participant }
      (merge registration { completed: true })
    )
    (match (map-get? members { member: participant })
      data (map-set members { member: participant }
        (merge data { events-participated: (+ (get events-participated data) u1) })
      )
      false
    )
    (add-reputation participant u8)
    (ok true)
  )
)

;; Deactivate an event (event creator or contract owner only).
(define-public (deactivate-event (event-id uint))
  (let (
    (caller tx-sender)
    (event  (unwrap! (map-get? events { event-id: event-id }) ERR-EVENT-NOT-FOUND))
  )
    (asserts! (or (is-eq caller (get creator event)) (is-eq caller CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
    (map-set events { event-id: event-id } (merge event { is-active: false }))
    (ok true)
  )
)

;; ============================================================
;; PUBLIC FUNCTIONS - MOD SUBMISSIONS
;; ============================================================

;; Submit a new mod for community review.  Earns a small reputation bonus.
(define-public (submit-mod
    (title       (string-ascii 64))
    (description (string-utf8 256))
    (version     (string-ascii 16))
  )
  (let (
    (caller tx-sender)
    (mod-id (+ (var-get mod-counter) u1))
  )
    (asserts! (is-member caller)      ERR-NOT-MEMBER)
    (asserts! (> (len title)   u0)    ERR-INVALID-INPUT)
    (asserts! (> (len version) u0)    ERR-INVALID-INPUT)
    (var-set mod-counter mod-id)
    (map-set mods { mod-id: mod-id }
      {
        submitter:    caller,
        title:        title,
        description:  description,
        version:      version,
        yes-votes:    u0,
        no-votes:     u0,
        is-approved:  false,
        submitted-at: stacks-block-height,
        proposal-id:  u0
      }
    )
    (add-reputation caller u3)
    (ok mod-id)
  )
)

;; Cast an informal community vote on a mod before it enters formal governance.
;; Once a mod is formally approved via execute-proposal it can no longer be voted on.
(define-public (vote-on-mod (mod-id uint) (vote-yes bool))
  (let (
    (caller   tx-sender)
    (mod-data (unwrap! (map-get? mods { mod-id: mod-id }) ERR-MOD-NOT-FOUND))
  )
    (asserts! (is-member caller)                                                            ERR-NOT-MEMBER)
    (asserts! (not (get is-approved mod-data))                                              ERR-PROPOSAL-ALREADY-EXECUTED)
    (asserts! (is-none (map-get? mod-votes { mod-id: mod-id, voter: caller }))              ERR-MOD-ALREADY-VOTED)
    (map-set mod-votes { mod-id: mod-id, voter: caller } { voted-yes: vote-yes })
    (if vote-yes
      (map-set mods { mod-id: mod-id }
        (merge mod-data { yes-votes: (+ (get yes-votes mod-data) u1) })
      )
      (map-set mods { mod-id: mod-id }
        (merge mod-data { no-votes: (+ (get no-votes mod-data) u1) })
      )
    )
    (add-reputation caller u1)
    (ok true)
  )
)

;; Bootstrap a gameplay parameter without a governance proposal (owner only).
;; Intended for initial game setup at deployment.
(define-public (initialize-parameter (param-key (string-ascii 32)) (param-value uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> (len param-key) u0)           ERR-INVALID-INPUT)
    (map-set gameplay-parameters { param-key: param-key }
      {
        value:               param-value,
        last-updated:        stacks-block-height,
        updated-by-proposal: u0
      }
    )
    (ok true)
  )
)

;; ============================================================
;; READ-ONLY FUNCTIONS
;; ============================================================

;; Membership
(define-read-only (get-member (addr principal))
  (map-get? members { member: addr })
)

(define-read-only (get-is-member (addr principal))
  (is-member addr)
)

(define-read-only (get-member-count)
  (var-get member-count)
)

;; Proposals
(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals { proposal-id: proposal-id })
)

(define-read-only (get-proposal-count)
  (var-get proposal-counter)
)

(define-read-only (get-proposal-vote (proposal-id uint) (voter principal))
  (map-get? proposal-votes { proposal-id: proposal-id, voter: voter })
)

(define-read-only (get-is-voting-open (proposal-id uint))
  (is-voting-open proposal-id)
)

;; Returns the current yes-vote percentage (0-100) for a given proposal.
(define-read-only (get-proposal-pass-percentage (proposal-id uint))
  (match (map-get? proposals { proposal-id: proposal-id })
    proposal
      (let ((total-votes (+ (get yes-votes proposal) (get no-votes proposal))))
        (some (calculate-pass-percentage (get yes-votes proposal) total-votes))
      )
    none
  )
)

;; Gameplay parameters
(define-read-only (get-parameter (param-key (string-ascii 32)))
  (map-get? gameplay-parameters { param-key: param-key })
)

;; Events
(define-read-only (get-event (event-id uint))
  (map-get? events { event-id: event-id })
)

(define-read-only (get-event-count)
  (var-get event-counter)
)

(define-read-only (get-event-registration (event-id uint) (participant principal))
  (map-get? event-registrations { event-id: event-id, participant: participant })
)

;; Mods
(define-read-only (get-mod (mod-id uint))
  (map-get? mods { mod-id: mod-id })
)

(define-read-only (get-mod-count)
  (var-get mod-counter)
)

(define-read-only (get-mod-vote (mod-id uint) (voter principal))
  (map-get? mod-votes { mod-id: mod-id, voter: voter })
)

;; Treasury
(define-read-only (get-treasury-balance)
  (var-get treasury-balance)
)
