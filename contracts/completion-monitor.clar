;; Completion Monitor Contract
;; Tracks task completion, manages scoring system, and handles achievements

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_MEMBER_NOT_FOUND (err u201))
(define-constant ERR_TASK_NOT_FOUND (err u202))
(define-constant ERR_COMPLETION_NOT_FOUND (err u203))
(define-constant ERR_INVALID_RATING (err u204))
(define-constant ERR_ALREADY_COMPLETED (err u205))
(define-constant ERR_INVALID_INPUT (err u206))
(define-constant ERR_ASSIGNMENT_NOT_FOUND (err u207))
(define-constant MAX_RATING u5)
(define-constant MIN_RATING u1)
(define-constant POINTS_PER_DIFFICULTY u10)
(define-constant STREAK_BONUS_THRESHOLD u5)
(define-constant STREAK_BONUS_MULTIPLIER u2)
(define-constant ACHIEVEMENT_THRESHOLD_BRONZE u10)
(define-constant ACHIEVEMENT_THRESHOLD_SILVER u25)
(define-constant ACHIEVEMENT_THRESHOLD_GOLD u50)

;; Data Variables
(define-data-var next-completion-id uint u1)
(define-data-var next-achievement-id uint u1)
(define-data-var total-completions uint u0)
(define-data-var total-points-awarded uint u0)

;; Data Maps
;; Task completion records
(define-map task-completions
  { completion-id: uint }
  {
    member-id: uint,
    task-id: uint,
    completed-at: uint,
    verification-hash: (string-ascii 64),
    quality-rating: uint,
    time-taken: uint,
    bonus-points: uint,
    verified-by: (optional principal),
    notes: (string-ascii 200),
    status: (string-ascii 20)
  }
)

;; Member performance tracking
(define-map member-performance
  { member-id: uint }
  {
    total-completions: uint,
    total-points: uint,
    current-streak: uint,
    best-streak: uint,
    average-rating: uint,
    last-completion: uint,
    completion-rate: uint,
    favorite-task-type: uint,
    total-time-contributed: uint
  }
)

;; Achievement system
(define-map achievements
  { achievement-id: uint }
  {
    name: (string-ascii 50),
    description: (string-ascii 100),
    requirement-type: (string-ascii 20),
    requirement-value: uint,
    points-reward: uint,
    badge-level: (string-ascii 10),
    created-at: uint
  }
)

;; Member achievements
(define-map member-achievements
  { member-id: uint, achievement-id: uint }
  {
    earned-at: uint,
    points-earned: uint,
    milestone-value: uint
  }
)

;; Weekly/Monthly statistics
(define-map period-stats
  { period-type: (string-ascii 10), period-value: uint, member-id: uint }
  {
    completions: uint,
    points-earned: uint,
    average-rating: uint,
    streak-count: uint,
    tasks-types: (list 10 uint)
  }
)

;; Family leaderboard
(define-map leaderboard-entries
  { period: (string-ascii 10), rank: uint }
  {
    member-id: uint,
    points: uint,
    completions: uint,
    average-rating: uint
  }
)

;; Task completion feedback
(define-map completion-feedback
  { completion-id: uint }
  {
    feedback-text: (string-ascii 300),
    improvement-suggestions: (string-ascii 200),
    photo-verification: bool,
    reviewer-id: uint,
    review-date: uint
  }
)

;; Public Functions

;; Mark task as completed
(define-public (mark-task-complete 
                (member-id uint) 
                (task-id uint) 
                (verification-hash (string-ascii 64))
                (time-taken uint)
                (notes (string-ascii 200)))
  (let 
    (
      (completion-id (var-get next-completion-id))
      (current-block stacks-block-height)
      (member-perf (default-to
        {
          total-completions: u0,
          total-points: u0,
          current-streak: u0,
          best-streak: u0,
          average-rating: u3,
          last-completion: u0,
          completion-rate: u100,
          favorite-task-type: u0,
          total-time-contributed: u0
        }
        (map-get? member-performance { member-id: member-id })
      ))
    )
    (asserts! (> (len verification-hash) u0) ERR_INVALID_INPUT)
    (asserts! (> time-taken u0) ERR_INVALID_INPUT)
    
    ;; Create completion record
    (map-set task-completions
      { completion-id: completion-id }
      {
        member-id: member-id,
        task-id: task-id,
        completed-at: current-block,
        verification-hash: verification-hash,
        quality-rating: u3, ;; Default rating, can be updated
        time-taken: time-taken,
        bonus-points: u0,
        verified-by: none,
        notes: notes,
        status: "completed"
      }
    )
    
    ;; Update member performance
    (let 
      (
        (new-streak (+ (get current-streak member-perf) u1))
        (new-total (+ (get total-completions member-perf) u1))
        (new-time (+ (get total-time-contributed member-perf) time-taken))
      )
      (map-set member-performance
        { member-id: member-id }
        {
          total-completions: new-total,
          total-points: (get total-points member-perf),
          current-streak: new-streak,
          best-streak: (if (> new-streak (get best-streak member-perf)) 
                          new-streak 
                          (get best-streak member-perf)),
          average-rating: (get average-rating member-perf),
          last-completion: current-block,
          completion-rate: (get completion-rate member-perf),
          favorite-task-type: (get favorite-task-type member-perf),
          total-time-contributed: new-time
        }
      )
    )
    
    ;; Update counters
    (var-set next-completion-id (+ completion-id u1))
    (var-set total-completions (+ (var-get total-completions) u1))
    
    ;; Check for achievements
    (unwrap-panic (check-and-award-achievements member-id))
    
    (ok completion-id)
  )
)

;; Verify completion with rating
(define-public (verify-completion (completion-id uint) (rating uint) (reviewer-notes (string-ascii 300)))
  (let 
    (
      (completion (unwrap! (map-get? task-completions { completion-id: completion-id }) ERR_COMPLETION_NOT_FOUND))
      (member-id (get member-id completion))
      (task-id (get task-id completion))
    )
    (asserts! (and (>= rating MIN_RATING) (<= rating MAX_RATING)) ERR_INVALID_RATING)
    
    ;; Update completion with rating
    (map-set task-completions
      { completion-id: completion-id }
      (merge completion {
        quality-rating: rating,
        verified-by: (some tx-sender),
        status: "verified"
      })
    )
    
    ;; Add feedback
    (map-set completion-feedback
      { completion-id: completion-id }
      {
        feedback-text: reviewer-notes,
        improvement-suggestions: "",
        photo-verification: (> (len (get verification-hash completion)) u0),
        reviewer-id: u0, ;; Would need member lookup
        review-date: stacks-block-height
      }
    )
    
    ;; Calculate and award points
    (let 
      (
        (base-points (* rating POINTS_PER_DIFFICULTY))
        (streak-bonus (calculate-streak-bonus member-id))
        (total-points (+ base-points streak-bonus))
      )
      (unwrap-panic (award-points member-id total-points))
      
      ;; Update completion with bonus
      (map-set task-completions
        { completion-id: completion-id }
        (merge completion { bonus-points: streak-bonus })
      )
    )
    
    (ok true)
  )
)

;; Award achievement to member
(define-public (award-achievement (member-id uint) (achievement-id uint) (milestone-value uint))
  (let 
    (
      (achievement (unwrap! (map-get? achievements { achievement-id: achievement-id }) ERR_TASK_NOT_FOUND))
      (current-block stacks-block-height)
    )
    ;; Check if already earned
    (asserts! (is-none (map-get? member-achievements { member-id: member-id, achievement-id: achievement-id })) ERR_ALREADY_COMPLETED)
    
    ;; Award achievement
    (map-set member-achievements
      { member-id: member-id, achievement-id: achievement-id }
      {
        earned-at: current-block,
        points-earned: (get points-reward achievement),
        milestone-value: milestone-value
      }
    )
    
    ;; Award points
    (unwrap-panic (award-points member-id (get points-reward achievement)))
    
    (ok true)
  )
)

;; Create new achievement
(define-public (create-achievement 
                (name (string-ascii 50))
                (description (string-ascii 100))
                (requirement-type (string-ascii 20))
                (requirement-value uint)
                (points-reward uint)
                (badge-level (string-ascii 10)))
  (let 
    (
      (achievement-id (var-get next-achievement-id))
      (current-block stacks-block-height)
    )
    (asserts! (> (len name) u0) ERR_INVALID_INPUT)
    (asserts! (> points-reward u0) ERR_INVALID_INPUT)
    
    (map-set achievements
      { achievement-id: achievement-id }
      {
        name: name,
        description: description,
        requirement-type: requirement-type,
        requirement-value: requirement-value,
        points-reward: points-reward,
        badge-level: badge-level,
        created-at: current-block
      }
    )
    
    (var-set next-achievement-id (+ achievement-id u1))
    (ok achievement-id)
  )
)

;; Update member streak (called when task is missed)
(define-public (break-member-streak (member-id uint))
  (let 
    (
      (member-perf (unwrap! (map-get? member-performance { member-id: member-id }) ERR_MEMBER_NOT_FOUND))
    )
    (map-set member-performance
      { member-id: member-id }
      (merge member-perf { current-streak: u0 })
    )
    (ok true)
  )
)

;; Read-only Functions

;; Get completion details
(define-read-only (get-completion-details (completion-id uint))
  (map-get? task-completions { completion-id: completion-id })
)

;; Get member performance
(define-read-only (get-member-performance (member-id uint))
  (map-get? member-performance { member-id: member-id })
)

;; Get member achievements
(define-read-only (get-member-achievements-list (member-id uint))
  (filter-member-achievements member-id (get-all-achievement-ids))
)

;; Get achievement details
(define-read-only (get-achievement-details (achievement-id uint))
  (map-get? achievements { achievement-id: achievement-id })
)

;; Get completion history for member
(define-read-only (get-member-completion-history (member-id uint))
  (filter-member-completions member-id (get-all-completion-ids))
)

;; Get completion feedback
(define-read-only (get-completion-feedback (completion-id uint))
  (map-get? completion-feedback { completion-id: completion-id })
)

;; Get leaderboard for period
(define-read-only (get-leaderboard (period (string-ascii 10)))
  (get-leaderboard-entries period)
)

;; Get system statistics
(define-read-only (get-system-stats)
  {
    total-completions: (var-get total-completions),
    total-points-awarded: (var-get total-points-awarded),
    next-completion-id: (var-get next-completion-id),
    next-achievement-id: (var-get next-achievement-id)
  }
)

;; Calculate contribution score for member
(define-read-only (calculate-member-contribution (member-id uint))
  (match (map-get? member-performance { member-id: member-id })
    member-perf
      {
        total-points: (get total-points member-perf),
        completion-percentage: (get completion-rate member-perf),
        current-streak: (get current-streak member-perf),
        contribution-score: (+ 
          (get total-points member-perf)
          (* (get current-streak member-perf) u5)
          (* (get completion-rate member-perf) u2)
        )
      }
    {
      total-points: u0,
      completion-percentage: u0,
      current-streak: u0,
      contribution-score: u0
    }
  )
)

;; Private Functions

;; Award points to member
(define-private (award-points (member-id uint) (points uint))
  (let 
    (
      (member-perf (default-to
        {
          total-completions: u0,
          total-points: u0,
          current-streak: u0,
          best-streak: u0,
          average-rating: u3,
          last-completion: u0,
          completion-rate: u100,
          favorite-task-type: u0,
          total-time-contributed: u0
        }
        (map-get? member-performance { member-id: member-id })
      ))
    )
    (map-set member-performance
      { member-id: member-id }
      (merge member-perf {
        total-points: (+ (get total-points member-perf) points)
      })
    )
    
    (var-set total-points-awarded (+ (var-get total-points-awarded) points))
    (ok true)
  )
)

;; Calculate streak bonus
(define-private (calculate-streak-bonus (member-id uint))
  (match (map-get? member-performance { member-id: member-id })
    member-perf
      (if (>= (get current-streak member-perf) STREAK_BONUS_THRESHOLD)
        (* (get current-streak member-perf) STREAK_BONUS_MULTIPLIER)
        u0
      )
    u0
  )
)

;; Check and award achievements
(define-private (check-and-award-achievements (member-id uint))
  (let 
    (
      (member-perf (unwrap! (map-get? member-performance { member-id: member-id }) ERR_MEMBER_NOT_FOUND))
      (completions (get total-completions member-perf))
    )
    ;; Check completion milestones
    (if (>= completions ACHIEVEMENT_THRESHOLD_BRONZE)
      (begin 
        (unwrap-panic (award-achievement member-id u1 completions))
        (ok true)
      )
      (ok true)
    )
  )
)

;; Filter completions for specific member
(define-private (filter-member-completions (member-id uint) (completion-ids (list 100 uint)))
  (fold filter-completions-helper completion-ids (list))
)

(define-private (filter-completions-helper (completion-id uint) (acc (list 100 uint)))
  (if (is-member-completion u1 completion-id) ;; Simplified for now
    (unwrap-panic (as-max-len? (append acc completion-id) u100))
    acc
  )
)

;; Check if completion belongs to member
(define-private (is-member-completion (member-id uint) (completion-id uint))
  (match (map-get? task-completions { completion-id: completion-id })
    completion (is-eq (get member-id completion) member-id)
    false
  )
)

;; Filter achievements for specific member
(define-private (filter-member-achievements (member-id uint) (achievement-ids (list 20 uint)))
  (fold filter-achievements-helper achievement-ids (list))
)

(define-private (filter-achievements-helper (achievement-id uint) (acc (list 20 uint)))
  (if (has-member-achievement u1 achievement-id) ;; Simplified for now
    (unwrap-panic (as-max-len? (append acc achievement-id) u20))
    acc
  )
)

;; Check if member has achievement
(define-private (has-member-achievement (member-id uint) (achievement-id uint))
  (is-some (map-get? member-achievements { member-id: member-id, achievement-id: achievement-id }))
)

;; Get all completion IDs (simplified)
(define-private (get-all-completion-ids)
  (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20
        u21 u22 u23 u24 u25 u26 u27 u28 u29 u30 u31 u32 u33 u34 u35 u36 u37 u38 u39 u40
        u41 u42 u43 u44 u45 u46 u47 u48 u49 u50 u51 u52 u53 u54 u55 u56 u57 u58 u59 u60
        u61 u62 u63 u64 u65 u66 u67 u68 u69 u70 u71 u72 u73 u74 u75 u76 u77 u78 u79 u80
        u81 u82 u83 u84 u85 u86 u87 u88 u89 u90 u91 u92 u93 u94 u95 u96 u97 u98 u99 u100)
)

;; Get all achievement IDs (simplified)
(define-private (get-all-achievement-ids)
  (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20)
)

;; Get leaderboard entries for period
(define-private (get-leaderboard-entries (period (string-ascii 10)))
  (list
    (map-get? leaderboard-entries { period: period, rank: u1 })
    (map-get? leaderboard-entries { period: period, rank: u2 })
    (map-get? leaderboard-entries { period: period, rank: u3 })
    (map-get? leaderboard-entries { period: period, rank: u4 })
    (map-get? leaderboard-entries { period: period, rank: u5 })
  )
)

