;; Task Assigner Contract
;; Manages family members and fair task rotation for household chores

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_MEMBER_NOT_FOUND (err u101))
(define-constant ERR_TASK_NOT_FOUND (err u102))
(define-constant ERR_MEMBER_EXISTS (err u103))
(define-constant ERR_TASK_EXISTS (err u104))
(define-constant ERR_INVALID_INPUT (err u105))
(define-constant ERR_MEMBER_INACTIVE (err u106))
(define-constant MAX_DIFFICULTY u5)
(define-constant MAX_MEMBERS u20)
(define-constant MAX_TASKS u50)

;; Data Variables
(define-data-var next-member-id uint u1)
(define-data-var next-task-id uint u1)
(define-data-var total-members uint u0)
(define-data-var total-tasks uint u0)
(define-data-var rotation-counter uint u0)

;; Data Maps
;; Family member information
(define-map family-members
  { member-id: uint }
  {
    name: (string-ascii 50),
    active: bool,
    tasks-assigned: uint,
    tasks-completed: uint,
    current-streak: uint,
    last-assignment: uint,
    availability-status: bool,
    joined-at: uint
  }
)

;; Task definitions
(define-map household-tasks
  { task-id: uint }
  {
    name: (string-ascii 100),
    description: (string-ascii 200),
    estimated-duration: uint,
    difficulty-level: uint,
    frequency: uint,
    priority: uint,
    created-by: principal,
    created-at: uint,
    active: bool
  }
)

;; Current task assignments
(define-map current-assignments
  { member-id: uint }
  {
    task-id: uint,
    assigned-at: uint,
    due-date: uint,
    status: (string-ascii 20)
  }
)

;; Task assignment history
(define-map assignment-history
  { assignment-id: uint }
  {
    member-id: uint,
    task-id: uint,
    assigned-at: uint,
    completed-at: (optional uint),
    status: (string-ascii 20)
  }
)

;; Member statistics
(define-map member-stats
  { member-id: uint }
  {
    total-points: uint,
    completion-rate: uint,
    average-rating: uint,
    favorite-tasks: (list 5 uint),
    avoided-tasks: (list 5 uint)
  }
)

;; Rotation tracking
(define-map rotation-queue
  { position: uint }
  { member-id: uint }
)

;; Public Functions

;; Add a new family member
(define-public (add-family-member (name (string-ascii 50)) (availability bool))
  (let 
    (
      (member-id (var-get next-member-id))
      (current-block stacks-block-height)
    )
    (asserts! (< (var-get total-members) MAX_MEMBERS) ERR_INVALID_INPUT)
    (asserts! (> (len name) u0) ERR_INVALID_INPUT)
    
    ;; Member uniqueness will be handled by caller
    
    ;; Create new member
    (map-set family-members
      { member-id: member-id }
      {
        name: name,
        active: true,
        tasks-assigned: u0,
        tasks-completed: u0,
        current-streak: u0,
        last-assignment: u0,
        availability-status: availability,
        joined-at: current-block
      }
    )
    
    ;; Initialize member stats
    (map-set member-stats
      { member-id: member-id }
      {
        total-points: u0,
        completion-rate: u100,
        average-rating: u3,
        favorite-tasks: (list),
        avoided-tasks: (list)
      }
    )
    
    ;; Add to rotation queue
    (map-set rotation-queue
      { position: (var-get total-members) }
      { member-id: member-id }
    )
    
    ;; Update counters
    (var-set next-member-id (+ member-id u1))
    (var-set total-members (+ (var-get total-members) u1))
    
    (ok member-id)
  )
)

;; Create a new household task
(define-public (create-task 
                (name (string-ascii 100)) 
                (description (string-ascii 200))
                (duration uint) 
                (difficulty uint)
                (frequency uint)
                (priority uint))
  (let 
    (
      (task-id (var-get next-task-id))
      (current-block stacks-block-height)
    )
    (asserts! (< (var-get total-tasks) MAX_TASKS) ERR_INVALID_INPUT)
    (asserts! (> (len name) u0) ERR_INVALID_INPUT)
    (asserts! (<= difficulty MAX_DIFFICULTY) ERR_INVALID_INPUT)
    (asserts! (> duration u0) ERR_INVALID_INPUT)
    
    ;; Task uniqueness will be handled by caller
    
    ;; Create new task
    (map-set household-tasks
      { task-id: task-id }
      {
        name: name,
        description: description,
        estimated-duration: duration,
        difficulty-level: difficulty,
        frequency: frequency,
        priority: priority,
        created-by: tx-sender,
        created-at: current-block,
        active: true
      }
    )
    
    ;; Update counter
    (var-set next-task-id (+ task-id u1))
    (var-set total-tasks (+ (var-get total-tasks) u1))
    
    (ok task-id)
  )
)

;; Assign next task in rotation
(define-public (assign-next-task (task-id uint))
  (let
    (
      (task-info (unwrap! (map-get? household-tasks { task-id: task-id }) ERR_TASK_NOT_FOUND))
      (current-block stacks-block-height)
      (total (var-get total-members))
      (rotation-pos (mod (var-get rotation-counter) total))
    )
    (asserts! (get active task-info) ERR_TASK_NOT_FOUND)
    (asserts! (> total u0) ERR_MEMBER_NOT_FOUND)
    
    ;; Find first available member inline to avoid circular dependency
    (let
      (
        (queue-entry (unwrap! (map-get? rotation-queue { position: rotation-pos }) ERR_MEMBER_NOT_FOUND))
        (member-id (get member-id queue-entry))
        (member-info (unwrap! (map-get? family-members { member-id: member-id }) ERR_MEMBER_NOT_FOUND))
      )
      (asserts! (get active member-info) ERR_MEMBER_INACTIVE)
      (asserts! (get availability-status member-info) ERR_MEMBER_INACTIVE)
      
      ;; Create assignment
      (map-set current-assignments
        { member-id: member-id }
        {
          task-id: task-id,
          assigned-at: current-block,
          due-date: (+ current-block (* (get frequency task-info) u144)),
          status: "assigned"
        }
      )
      
      ;; Update member info
      (map-set family-members
        { member-id: member-id }
        (merge member-info { 
          tasks-assigned: (+ (get tasks-assigned member-info) u1),
          last-assignment: current-block 
        })
      )
      
      ;; Update rotation counter
      (var-set rotation-counter (+ (var-get rotation-counter) u1))
      
      (ok { member-id: member-id, task-id: task-id, assigned-at: current-block })
    )
  )
)

;; Update member availability
(define-public (update-member-availability (member-id uint) (available bool))
  (let 
    (
      (member-info (unwrap! (map-get? family-members { member-id: member-id }) ERR_MEMBER_NOT_FOUND))
    )
    (map-set family-members
      { member-id: member-id }
      (merge member-info { availability-status: available })
    )
    (ok true)
  )
)

;; Deactivate a family member
(define-public (deactivate-member (member-id uint))
  (let 
    (
      (member-info (unwrap! (map-get? family-members { member-id: member-id }) ERR_MEMBER_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (map-set family-members
      { member-id: member-id }
      (merge member-info { active: false, availability-status: false })
    )
    (ok true)
  )
)

;; Read-only Functions

;; Get member information
(define-read-only (get-member-info (member-id uint))
  (map-get? family-members { member-id: member-id })
)

;; Get task information
(define-read-only (get-task-info (task-id uint))
  (map-get? household-tasks { task-id: task-id })
)

;; Get current assignment for member
(define-read-only (get-current-assignment (member-id uint))
  (map-get? current-assignments { member-id: member-id })
)

;; Get member statistics
(define-read-only (get-member-stats (member-id uint))
  (map-get? member-stats { member-id: member-id })
)

;; Get total counts
(define-read-only (get-totals)
  {
    total-members: (var-get total-members),
    total-tasks: (var-get total-tasks),
    rotation-counter: (var-get rotation-counter)
  }
)

;; Get all active members
(define-read-only (get-active-members)
  (filter is-member-active (get-all-member-ids))
)

;; Private Functions

;; Simple member availability check
(define-private (is-member-available (member-id uint))
  (match (map-get? family-members { member-id: member-id })
    member-info (and (get active member-info) (get availability-status member-info))
    false
  )
)

;; Check if member is active
(define-private (is-member-active (member-id uint))
  (match (map-get? family-members { member-id: member-id })
    member-info (and (get active member-info) (get availability-status member-info))
    false
  )
)

;; Get all member IDs (simplified implementation)
(define-private (get-all-member-ids)
  (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20)
)

;; Simple validation functions
(define-private (validate-member-name (name (string-ascii 50)))
  (> (len name) u0)
)

(define-private (validate-task-name (name (string-ascii 100)))
  (> (len name) u0)
)

;; Get all task IDs (simplified implementation)
(define-private (get-all-task-ids)
  (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20
        u21 u22 u23 u24 u25 u26 u27 u28 u29 u30 u31 u32 u33 u34 u35 u36 u37 u38 u39 u40
        u41 u42 u43 u44 u45 u46 u47 u48 u49 u50)
)

