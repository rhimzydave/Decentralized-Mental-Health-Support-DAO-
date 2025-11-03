(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-insufficient-funds (err u102))
(define-constant err-already-voted (err u103))
(define-constant err-proposal-ended (err u104))
(define-constant err-unauthorized (err u105))
(define-constant err-invalid-amount (err u106))
(define-constant err-alert-not-found (err u107))
(define-constant err-alert-resolved (err u108))
(define-constant err-not-responder (err u109))

(define-constant badge-first-responder u1)
(define-constant badge-top-voter u2)
(define-constant badge-generous-donor u3)
(define-constant badge-mentor-master u4)
(define-constant badge-community-builder u5)

(define-constant err-invalid-mood (err u110))
(define-constant err-already-logged-today (err u111))
(define-constant err-commitment-mismatch (err u112))

(define-data-var next-journal-id uint u1)
(define-data-var community-mood-sum uint u0)
(define-data-var community-mood-count uint u0)

(define-data-var next-badge-award-id uint u1)

(define-data-var next-alert-id uint u1)

(define-data-var next-proposal-id uint u1)
(define-data-var next-member-id uint u1)
(define-data-var treasury-balance uint u0)

(define-map members
  { member-id: uint }
  {
    address: principal,
    contribution-score: uint,
    join-block: uint,
    active: bool
  }
)

(define-map member-lookup
  { address: principal }
  { member-id: uint }
)

(define-map proposals
  {
    proposal-id: uint
  }
  {
    proposer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    funding-amount: uint,
    votes-for: uint,
    votes-against: uint,
    end-block: uint,
    executed: bool,
    proposal-type: (string-ascii 20)
  }
)

(define-map votes
  {
    proposal-id: uint,
    voter: principal
  }
  {
    vote: bool,
    voting-power: uint
  }
)

(define-map support-requests
  {
    request-id: uint
  }
  {
    requester: principal,
    category: (string-ascii 50),
    description: (string-ascii 300),
    urgency: uint,
    funded-amount: uint,
    status: (string-ascii 20),
    created-block: uint
  }
)

(define-data-var next-request-id uint u1)

(define-public (join-dao)
  (let
    (
      (member-id (var-get next-member-id))
      (caller tx-sender)
    )
    (asserts! (is-none (map-get? member-lookup { address: caller })) err-unauthorized)
    (map-set members
      { member-id: member-id }
      {
        address: caller,
        contribution-score: u0,
        join-block: stacks-block-height,
        active: true
      }
    )
    (map-set member-lookup { address: caller } { member-id: member-id })
    (var-set next-member-id (+ member-id u1))
    (ok member-id)
  )
)

(define-public (contribute-funds (amount uint))
  (let
    (
      (member-data (get-member-data tx-sender))
    )
    (asserts! (is-some member-data) err-not-found)
    (asserts! (> amount u0) err-invalid-amount)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set treasury-balance (+ (var-get treasury-balance) amount))
    (update-contribution-score tx-sender amount)
    (ok true)
  )
)

(define-public (create-proposal (title (string-ascii 100)) (description (string-ascii 500)) (funding-amount uint) (proposal-type (string-ascii 20)))
  (let
    (
      (proposal-id (var-get next-proposal-id))
      (member-data (get-member-data tx-sender))
    )
    (asserts! (is-some member-data) err-not-found)
    (asserts! (<= funding-amount (var-get treasury-balance)) err-insufficient-funds)
    (map-set proposals
      { proposal-id: proposal-id }
      {
        proposer: tx-sender,
        title: title,
        description: description,
        funding-amount: funding-amount,
        votes-for: u0,
        votes-against: u0,
        end-block: (+ stacks-block-height u144),
        executed: false,
        proposal-type: proposal-type
      }
    )
    (var-set next-proposal-id (+ proposal-id u1))
    (ok proposal-id)
  )
)

(define-public (vote-on-proposal (proposal-id uint) (vote bool))
  (let
    (
      (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) err-not-found))
      (member-data (unwrap! (get-member-data tx-sender) err-not-found))
      (voting-power (calculate-voting-power tx-sender))
    )
    (asserts! (is-none (map-get? votes { proposal-id: proposal-id, voter: tx-sender })) err-already-voted)
    (asserts! (< stacks-block-height (get end-block proposal)) err-proposal-ended)
    (map-set votes
      { proposal-id: proposal-id, voter: tx-sender }
      { vote: vote, voting-power: voting-power }
    )
    (if vote
      (map-set proposals
        { proposal-id: proposal-id }
        (merge proposal { votes-for: (+ (get votes-for proposal) voting-power) })
      )
      (map-set proposals
        { proposal-id: proposal-id }
        (merge proposal { votes-against: (+ (get votes-against proposal) voting-power) })
      )
    )
    (update-contribution-score tx-sender u10)
    (ok true)
  )
)

(define-public (execute-proposal (proposal-id uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) err-not-found))
    )
    (asserts! (>= stacks-block-height (get end-block proposal)) err-proposal-ended)
    (asserts! (not (get executed proposal)) err-unauthorized)
    (asserts! (> (get votes-for proposal) (get votes-against proposal)) err-unauthorized)
    (if (is-eq (get proposal-type proposal) "funding")
      (begin
        (try! (as-contract (stx-transfer? (get funding-amount proposal) tx-sender (get proposer proposal))))
        (var-set treasury-balance (- (var-get treasury-balance) (get funding-amount proposal)))
      )
      true
    )
    (map-set proposals
      { proposal-id: proposal-id }
      (merge proposal { executed: true })
    )
    (ok true)
  )
)

(define-public (create-support-request (category (string-ascii 50)) (description (string-ascii 300)) (urgency uint))
  (let
    (
      (request-id (var-get next-request-id))
      (member-data (get-member-data tx-sender))
    )
    (asserts! (is-some member-data) err-not-found)
    (asserts! (<= urgency u5) err-invalid-amount)
    (map-set support-requests
      { request-id: request-id }
      {
        requester: tx-sender,
        category: category,
        description: description,
        urgency: urgency,
        funded-amount: u0,
        status: "open",
        created-block: stacks-block-height
      }
    )
    (var-set next-request-id (+ request-id u1))
    (ok request-id)
  )
)

(define-public (fund-support-request (request-id uint) (amount uint))
  (let
    (
      (request (unwrap! (map-get? support-requests { request-id: request-id }) err-not-found))
      (member-data (unwrap! (get-member-data tx-sender) err-not-found))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (is-eq (get status request) "open") err-unauthorized)
    (try! (stx-transfer? amount tx-sender (get requester request)))
    (map-set support-requests
      { request-id: request-id }
      (merge request { funded-amount: (+ (get funded-amount request) amount) })
    )
    (update-contribution-score tx-sender (/ amount u2))
    (ok true)
  )
)

(define-public (close-support-request (request-id uint))
  (let
    (
      (request (unwrap! (map-get? support-requests { request-id: request-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get requester request)) err-unauthorized)
    (map-set support-requests
      { request-id: request-id }
      (merge request { status: "closed" })
    )
    (ok true)
  )
)

(define-private (get-member-data (address principal))
  (match (map-get? member-lookup { address: address })
    member-lookup-data
    (map-get? members { member-id: (get member-id member-lookup-data) })
    none
  )
)

(define-private (calculate-voting-power (address principal))
  (match (get-member-data address)
    member-data
    (let
      (
        (base-power u100)
        (contribution-bonus (/ (get contribution-score member-data) u10))
        (tenure-bonus (/ (- stacks-block-height (get join-block member-data)) u1000))
      )
      (+ base-power contribution-bonus tenure-bonus)
    )
    u0
  )
)

(define-private (update-contribution-score (address principal) (points uint))
  (match (map-get? member-lookup { address: address })
    member-lookup-data
    (let
      (
        (member-id (get member-id member-lookup-data))
        (current-member (unwrap-panic (map-get? members { member-id: member-id })))
      )
      (map-set members
        { member-id: member-id }
        (merge current-member { contribution-score: (+ (get contribution-score current-member) points) })
      )
    )
    false
  )
)

(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals { proposal-id: proposal-id })
)

(define-read-only (get-member-info (address principal))
  (get-member-data address)
)

(define-read-only (get-support-request (request-id uint))
  (map-get? support-requests { request-id: request-id })
)

(define-read-only (get-treasury-balance)
  (var-get treasury-balance)
)

(define-read-only (get-voting-power (address principal))
  (calculate-voting-power address)
)

(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? votes { proposal-id: proposal-id, voter: voter })
)



(define-map crisis-alerts
  { alert-id: uint }
  {
    severity: uint,
    location-hint: (string-ascii 50),
    timestamp: uint,
    responder-count: uint,
    status: (string-ascii 20),
    reward-pool: uint
  }
)

(define-map crisis-responses
  { alert-id: uint, responder: principal }
  {
    response-type: (string-ascii 30),
    contact-info: (string-ascii 100),
    responded-at: uint
  }
)

(define-public (trigger-crisis-alert (severity uint) (location-hint (string-ascii 50)))
  (let
    (
      (alert-id (var-get next-alert-id))
      (member-data (get-member-data tx-sender))
    )
    (asserts! (is-some member-data) err-not-found)
    (asserts! (<= severity u5) err-invalid-amount)
    (map-set crisis-alerts
      { alert-id: alert-id }
      {
        severity: severity,
        location-hint: location-hint,
        timestamp: stacks-block-height,
        responder-count: u0,
        status: "active",
        reward-pool: u0
      }
    )
    (var-set next-alert-id (+ alert-id u1))
    (ok alert-id)
  )
)

(define-public (respond-to-crisis (alert-id uint) (response-type (string-ascii 30)) (contact-info (string-ascii 100)))
  (let
    (
      (alert (unwrap! (map-get? crisis-alerts { alert-id: alert-id }) err-alert-not-found))
      (member-data (unwrap! (get-member-data tx-sender) err-not-found))
    )
    (asserts! (is-eq (get status alert) "active") err-alert-resolved)
    (map-set crisis-responses
      { alert-id: alert-id, responder: tx-sender }
      {
        response-type: response-type,
        contact-info: contact-info,
        responded-at: stacks-block-height
      }
    )
    (map-set crisis-alerts
      { alert-id: alert-id }
      (merge alert { responder-count: (+ (get responder-count alert) u1) })
    )
    (update-contribution-score tx-sender u25)
    (ok true)
  )
)

(define-public (resolve-crisis-alert (alert-id uint))
  (let
    (
      (alert (unwrap! (map-get? crisis-alerts { alert-id: alert-id }) err-alert-not-found))
    )
    (asserts! (is-eq (get status alert) "active") err-alert-resolved)
    (map-set crisis-alerts
      { alert-id: alert-id }
      (merge alert { status: "resolved" })
    )
    (ok true)
  )
)

(define-read-only (get-crisis-alert (alert-id uint))
  (map-get? crisis-alerts { alert-id: alert-id })
)

(define-read-only (get-crisis-response (alert-id uint) (responder principal))
  (map-get? crisis-responses { alert-id: alert-id, responder: responder })
)

(define-data-var next-mentorship-id uint u1)

(define-map mentors
  { mentor-id: uint }
  {
    mentor-address: principal,
    specializations: (string-ascii 100),
    max-mentees: uint,
    current-mentees: uint,
    rating-total: uint,
    rating-count: uint,
    active: bool
  }
)

(define-map mentor-lookup
  { address: principal }
  { mentor-id: uint }
)

(define-map mentorships
  { mentorship-id: uint }
  {
    mentor: principal,
    mentee: principal,
    topic: (string-ascii 80),
    start-block: uint,
    status: (string-ascii 15),
    completion-rating: uint
  }
)

(define-public (register-as-mentor (specializations (string-ascii 100)) (max-mentees uint))
  (let
    (
      (mentor-id (var-get next-mentorship-id))
      (member-data (get-member-data tx-sender))
    )
    (asserts! (is-some member-data) err-not-found)
    (asserts! (is-none (map-get? mentor-lookup { address: tx-sender })) err-unauthorized)
    (asserts! (and (> max-mentees u0) (<= max-mentees u5)) err-invalid-amount)
    (map-set mentors
      { mentor-id: mentor-id }
      {
        mentor-address: tx-sender,
        specializations: specializations,
        max-mentees: max-mentees,
        current-mentees: u0,
        rating-total: u0,
        rating-count: u0,
        active: true
      }
    )
    (map-set mentor-lookup { address: tx-sender } { mentor-id: mentor-id })
    (var-set next-mentorship-id (+ mentor-id u1))
    (update-contribution-score tx-sender u30)
    (ok mentor-id)
  )
)

(define-public (request-mentorship (mentor-address principal) (topic (string-ascii 80)))
  (let
    (
      (mentorship-id (var-get next-mentorship-id))
      (mentor-lookup-data (unwrap! (map-get? mentor-lookup { address: mentor-address }) err-not-found))
      (mentor-data (unwrap! (map-get? mentors { mentor-id: (get mentor-id mentor-lookup-data) }) err-not-found))
      (member-data (unwrap! (get-member-data tx-sender) err-not-found))
    )
    (asserts! (get active mentor-data) err-unauthorized)
    (asserts! (< (get current-mentees mentor-data) (get max-mentees mentor-data)) err-insufficient-funds)
    (map-set mentorships
      { mentorship-id: mentorship-id }
      {
        mentor: mentor-address,
        mentee: tx-sender,
        topic: topic,
        start-block: stacks-block-height,
        status: "active",
        completion-rating: u0
      }
    )
    (map-set mentors
      { mentor-id: (get mentor-id mentor-lookup-data) }
      (merge mentor-data { current-mentees: (+ (get current-mentees mentor-data) u1) })
    )
    (var-set next-mentorship-id (+ mentorship-id u1))
    (ok mentorship-id)
  )
)

(define-public (complete-mentorship (mentorship-id uint) (rating uint))
  (let
    (
      (mentorship (unwrap! (map-get? mentorships { mentorship-id: mentorship-id }) err-not-found))
      (mentor-lookup-data (unwrap! (map-get? mentor-lookup { address: (get mentor mentorship) }) err-not-found))
      (mentor-data (unwrap! (map-get? mentors { mentor-id: (get mentor-id mentor-lookup-data) }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get mentee mentorship)) err-unauthorized)
    (asserts! (is-eq (get status mentorship) "active") err-unauthorized)
    (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-amount)
    (map-set mentorships
      { mentorship-id: mentorship-id }
      (merge mentorship { status: "completed", completion-rating: rating })
    )
    (map-set mentors
      { mentor-id: (get mentor-id mentor-lookup-data) }
      (merge mentor-data {
        current-mentees: (- (get current-mentees mentor-data) u1),
        rating-total: (+ (get rating-total mentor-data) rating),
        rating-count: (+ (get rating-count mentor-data) u1)
      })
    )
    (update-contribution-score (get mentor mentorship) (+ u50 (* rating u10)))
    (update-contribution-score tx-sender u20)
    (ok true)
  )
)

(define-read-only (get-mentor-info (mentor-address principal))
  (match (map-get? mentor-lookup { address: mentor-address })
    mentor-lookup-data
    (map-get? mentors { mentor-id: (get mentor-id mentor-lookup-data) })
    none
  )
)

(define-read-only (get-mentorship (mentorship-id uint))
  (map-get? mentorships { mentorship-id: mentorship-id })
)


(define-map user-badges
  { user: principal, badge-type: uint }
  { 
    awarded-at: uint,
    badge-level: uint,
    award-id: uint
  }
)

(define-map badge-metadata
  { badge-type: uint }
  {
    name: (string-ascii 30),
    description: (string-ascii 100),
    requirement-value: uint
  }
)

(define-public (initialize-badges)
  (begin
    (map-set badge-metadata { badge-type: badge-first-responder } 
      { name: "First Responder", description: "Responded to your first crisis alert", requirement-value: u1 })
    (map-set badge-metadata { badge-type: badge-top-voter } 
      { name: "Democracy Champion", description: "Voted on 10+ proposals", requirement-value: u10 })
    (map-set badge-metadata { badge-type: badge-generous-donor } 
      { name: "Generous Soul", description: "Contributed 1000+ STX to treasury", requirement-value: u1000 })
    (map-set badge-metadata { badge-type: badge-mentor-master } 
      { name: "Mentor Legend", description: "Completed 5+ mentorship sessions", requirement-value: u5 })
    (map-set badge-metadata { badge-type: badge-community-builder } 
      { name: "Community Builder", description: "Helped 20+ support requests", requirement-value: u20 })
    (ok true)
  )
)

(define-public (award-badge (user principal) (badge-type uint))
  (let
    (
      (award-id (var-get next-badge-award-id))
      (existing-badge (map-get? user-badges { user: user, badge-type: badge-type }))
    )
    (asserts! (is-none existing-badge) err-unauthorized)
    (map-set user-badges 
      { user: user, badge-type: badge-type }
      {
        awarded-at: stacks-block-height,
        badge-level: u1,
        award-id: award-id
      }
    )
    (var-set next-badge-award-id (+ award-id u1))
    (update-contribution-score user u100)
    (ok award-id)
  )
)

(define-public (check-and-award-achievements (user principal))
  (let
    (
      (member-data (unwrap! (get-member-data user) err-not-found))
      (contribution-score (get contribution-score member-data))
    )
    (if (and (>= contribution-score u1000) (is-none (map-get? user-badges { user: user, badge-type: badge-generous-donor })))
      (begin (try! (award-badge user badge-generous-donor)) true)
      true
    )
    (if (and (>= contribution-score u500) (is-none (map-get? user-badges { user: user, badge-type: badge-community-builder })))
      (begin (try! (award-badge user badge-community-builder)) true)
      true
    )
    (ok true)
  )
)

(define-read-only (get-user-badge (user principal) (badge-type uint))
  (map-get? user-badges { user: user, badge-type: badge-type })
)

(define-read-only (get-badge-info (badge-type uint))
  (map-get? badge-metadata { badge-type: badge-type })
)

(define-read-only (has-badge (user principal) (badge-type uint))
  (is-some (map-get? user-badges { user: user, badge-type: badge-type }))
)


(define-data-var next-check-in-pair-id uint u1)

(define-map check-in-pairs
  { pair-id: uint }
  {
    member-one: principal,
    member-two: principal,
    frequency-blocks: uint,
    last-check-in: uint,
    current-streak: uint,
    total-check-ins: uint,
    active: bool
  }
)

(define-map pair-lookup
  { member: principal, partner: principal }
  { pair-id: uint }
)

(define-public (create-check-in-pair (partner principal) (frequency-blocks uint))
  (let
    (
      (pair-id (var-get next-check-in-pair-id))
      (member-data (unwrap! (get-member-data tx-sender) err-not-found))
      (partner-data (unwrap! (get-member-data partner) err-not-found))
    )
    (asserts! (not (is-eq tx-sender partner)) err-unauthorized)
    (asserts! (and (>= frequency-blocks u144) (<= frequency-blocks u1008)) err-invalid-amount)
    (map-set check-in-pairs
      { pair-id: pair-id }
      {
        member-one: tx-sender,
        member-two: partner,
        frequency-blocks: frequency-blocks,
        last-check-in: stacks-block-height,
        current-streak: u0,
        total-check-ins: u0,
        active: true
      }
    )
    (map-set pair-lookup { member: tx-sender, partner: partner } { pair-id: pair-id })
    (map-set pair-lookup { member: partner, partner: tx-sender } { pair-id: pair-id })
    (var-set next-check-in-pair-id (+ pair-id u1))
    (ok pair-id)
  )
)

(define-public (log-check-in (pair-id uint))
  (let
    (
      (pair (unwrap! (map-get? check-in-pairs { pair-id: pair-id }) err-not-found))
      (is-participant (or (is-eq tx-sender (get member-one pair)) (is-eq tx-sender (get member-two pair))))
      (blocks-since-last (- stacks-block-height (get last-check-in pair)))
      (is-on-time (<= blocks-since-last (* (get frequency-blocks pair) u2)))
      (new-streak (if is-on-time (+ (get current-streak pair) u1) u1))
      (streak-bonus (* new-streak u5))
    )
    (asserts! is-participant err-unauthorized)
    (asserts! (get active pair) err-unauthorized)
    (map-set check-in-pairs
      { pair-id: pair-id }
      (merge pair {
        last-check-in: stacks-block-height,
        current-streak: new-streak,
        total-check-ins: (+ (get total-check-ins pair) u1)
      })
    )
    (update-contribution-score (get member-one pair) (+ u15 streak-bonus))
    (update-contribution-score (get member-two pair) (+ u15 streak-bonus))
    (ok new-streak)
  )
)

(define-public (deactivate-check-in-pair (pair-id uint))
  (let
    (
      (pair (unwrap! (map-get? check-in-pairs { pair-id: pair-id }) err-not-found))
      (is-participant (or (is-eq tx-sender (get member-one pair)) (is-eq tx-sender (get member-two pair))))
    )
    (asserts! is-participant err-unauthorized)
    (map-set check-in-pairs { pair-id: pair-id } (merge pair { active: false }))
    (ok true)
  )
)

(define-read-only (get-check-in-pair (pair-id uint))
  (map-get? check-in-pairs { pair-id: pair-id })
)

(define-read-only (get-pair-by-members (member principal) (partner principal))
  (match (map-get? pair-lookup { member: member, partner: partner })
    lookup-data (map-get? check-in-pairs { pair-id: (get pair-id lookup-data) })
    none
  )
)

(define-map journal-entries
  { entry-id: uint }
  {
    commitment-hash: (buff 32),
    mood-score: (optional uint),
    logged-block: uint,
    revealed: bool
  }
)

(define-map user-journal-state
  { user: principal }
  {
    current-streak: uint,
    longest-streak: uint,
    total-entries: uint,
    last-log-block: uint,
    average-mood: uint
  }
)

(define-map daily-log-tracker
  { user: principal, day-key: uint }
  { logged: bool }
)

(define-public (log-wellness-entry (mood-score uint) (commitment (buff 32)))
  (let
    (
      (entry-id (var-get next-journal-id))
      (member-data (unwrap! (get-member-data tx-sender) err-not-found))
      (day-key (/ stacks-block-height u144))
      (current-state (default-to 
        { current-streak: u0, longest-streak: u0, total-entries: u0, last-log-block: u0, average-mood: u5 }
        (map-get? user-journal-state { user: tx-sender })))
      (blocks-since-last (- stacks-block-height (get last-log-block current-state)))
      (is-consecutive (<= blocks-since-last u288))
      (new-streak (if (and is-consecutive (> (get current-streak current-state) u0)) 
                      (+ (get current-streak current-state) u1) 
                      u1))
      (new-longest (if (> new-streak (get longest-streak current-state)) 
                       new-streak 
                       (get longest-streak current-state)))
      (streak-bonus (if (> new-streak u6) (* (/ new-streak u7) u10) u0))
    )
    (asserts! (and (>= mood-score u1) (<= mood-score u10)) err-invalid-mood)
    (asserts! (is-none (map-get? daily-log-tracker { user: tx-sender, day-key: day-key })) err-already-logged-today)
    
    (map-set journal-entries { entry-id: entry-id }
      { commitment-hash: commitment, mood-score: (some mood-score), logged-block: stacks-block-height, revealed: false })
    (map-set daily-log-tracker { user: tx-sender, day-key: day-key } { logged: true })
    (map-set user-journal-state { user: tx-sender }
      (merge current-state {
        current-streak: new-streak,
        longest-streak: new-longest,
        total-entries: (+ (get total-entries current-state) u1),
        last-log-block: stacks-block-height,
        average-mood: (/ (+ (* (get average-mood current-state) (get total-entries current-state)) mood-score)
                         (+ (get total-entries current-state) u1))
      }))
    
    (var-set community-mood-sum (+ (var-get community-mood-sum) mood-score))
    (var-set community-mood-count (+ (var-get community-mood-count) u1))
    (var-set next-journal-id (+ entry-id u1))
    (update-contribution-score tx-sender (+ u5 streak-bonus))
    (ok { entry-id: entry-id, streak: new-streak })
  )
)

(define-read-only (get-wellness-stats (user principal))
  (map-get? user-journal-state { user: user })
)

(define-read-only (get-community-mood-average)
  (if (> (var-get community-mood-count) u0)
    (ok (/ (* (var-get community-mood-sum) u100) (var-get community-mood-count)))
    (ok u500)
  )
)

(define-read-only (get-journal-entry (entry-id uint))
  (map-get? journal-entries { entry-id: entry-id })
)