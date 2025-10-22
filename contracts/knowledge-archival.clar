;; Indigenous Knowledge Archival System
;; Manages cultural knowledge archival with community-controlled access and sharing protocols

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-access-level (err u104))
(define-constant err-not-community-member (err u105))

;; Access levels
(define-constant ACCESS-PUBLIC u1)
(define-constant ACCESS-COMMUNITY u2)
(define-constant ACCESS-RESTRICTED u3)
(define-constant ACCESS-SACRED u4)

;; Data Variables
(define-data-var knowledge-entry-nonce uint u0)
(define-data-var language-project-nonce uint u0)
(define-data-var practice-entry-nonce uint u0)

;; Data Maps

;; Knowledge entries with metadata and access control
(define-map knowledge-entries
  { entry-id: uint }
  {
    title: (string-ascii 100),
    description: (string-utf8 500),
    creator: principal,
    access-level: uint,
    category: (string-ascii 50),
    created-at: uint,
    verified: bool,
    community-id: uint
  }
)

;; Language preservation projects
(define-map language-projects
  { project-id: uint }
  {
    language-name: (string-utf8 100),
    description: (string-utf8 500),
    coordinator: principal,
    status: (string-ascii 20),
    audio-count: uint,
    video-count: uint,
    text-count: uint,
    created-at: uint,
    community-id: uint
  }
)

;; Traditional practice documentation
(define-map practice-entries
  { practice-id: uint }
  {
    practice-name: (string-utf8 100),
    description: (string-utf8 500),
    knowledge-keeper: principal,
    access-level: uint,
    seasonal: bool,
    documented-at: uint,
    community-id: uint
  }
)

;; Community membership for access control
(define-map community-members
  { member: principal, community-id: uint }
  { approved: bool, role: (string-ascii 20), joined-at: uint }
)

;; Access permissions for knowledge entries
(define-map access-permissions
  { entry-id: uint, member: principal }
  { granted: bool, granted-by: principal, granted-at: uint }
)

;; Intellectual property assertions
(define-map ip-assertions
  { entry-id: uint }
  {
    owner-community: uint,
    assertion-text: (string-utf8 300),
    registered-at: uint,
    enforced: bool
  }
)

;; Read-only functions

(define-read-only (get-knowledge-entry (entry-id uint))
  (map-get? knowledge-entries { entry-id: entry-id })
)

(define-read-only (get-language-project (project-id uint))
  (map-get? language-projects { project-id: project-id })
)

(define-read-only (get-practice-entry (practice-id uint))
  (map-get? practice-entries { practice-id: practice-id })
)

(define-read-only (get-community-member (member principal) (community-id uint))
  (map-get? community-members { member: member, community-id: community-id })
)

(define-read-only (check-access-permission (entry-id uint) (member principal))
  (map-get? access-permissions { entry-id: entry-id, member: member })
)

(define-read-only (get-ip-assertion (entry-id uint))
  (map-get? ip-assertions { entry-id: entry-id })
)

(define-read-only (get-current-entry-nonce)
  (ok (var-get knowledge-entry-nonce))
)

(define-read-only (get-current-language-nonce)
  (ok (var-get language-project-nonce))
)

(define-read-only (get-current-practice-nonce)
  (ok (var-get practice-entry-nonce))
)

;; Private functions

(define-private (is-community-member (member principal) (community-id uint))
  (match (map-get? community-members { member: member, community-id: community-id })
    membership (get approved membership)
    false
  )
)

;; Public functions

;; Register as community member
(define-public (register-community-member (community-id uint) (role (string-ascii 20)))
  (let
    (
      (member tx-sender)
    )
    (asserts! (is-none (map-get? community-members { member: member, community-id: community-id }))
      err-already-exists)
    (ok (map-set community-members
      { member: member, community-id: community-id }
      { approved: true, role: role, joined-at: stacks-block-height }
    ))
  )
)

;; Create knowledge entry
(define-public (create-knowledge-entry 
  (title (string-ascii 100))
  (description (string-utf8 500))
  (access-level uint)
  (category (string-ascii 50))
  (community-id uint))
  (let
    (
      (entry-id (+ (var-get knowledge-entry-nonce) u1))
      (creator tx-sender)
    )
    (asserts! (is-community-member creator community-id) err-not-community-member)
    (asserts! (and (>= access-level ACCESS-PUBLIC) (<= access-level ACCESS-SACRED))
      err-invalid-access-level)
    (map-set knowledge-entries
      { entry-id: entry-id }
      {
        title: title,
        description: description,
        creator: creator,
        access-level: access-level,
        category: category,
        created-at: stacks-block-height,
        verified: false,
        community-id: community-id
      }
    )
    (var-set knowledge-entry-nonce entry-id)
    (ok entry-id)
  )
)

;; Create language preservation project
(define-public (create-language-project
  (language-name (string-utf8 100))
  (description (string-utf8 500))
  (community-id uint))
  (let
    (
      (project-id (+ (var-get language-project-nonce) u1))
      (coordinator tx-sender)
    )
    (asserts! (is-community-member coordinator community-id) err-not-community-member)
    (map-set language-projects
      { project-id: project-id }
      {
        language-name: language-name,
        description: description,
        coordinator: coordinator,
        status: "active",
        audio-count: u0,
        video-count: u0,
        text-count: u0,
        created-at: stacks-block-height,
        community-id: community-id
      }
    )
    (var-set language-project-nonce project-id)
    (ok project-id)
  )
)

;; Update language project documentation counts
(define-public (update-language-documentation
  (project-id uint)
  (audio-delta uint)
  (video-delta uint)
  (text-delta uint))
  (let
    (
      (project (unwrap! (map-get? language-projects { project-id: project-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get coordinator project)) err-unauthorized)
    (ok (map-set language-projects
      { project-id: project-id }
      (merge project {
        audio-count: (+ (get audio-count project) audio-delta),
        video-count: (+ (get video-count project) video-delta),
        text-count: (+ (get text-count project) text-delta)
      })
    ))
  )
)

;; Document traditional practice
(define-public (document-practice
  (practice-name (string-utf8 100))
  (description (string-utf8 500))
  (access-level uint)
  (seasonal bool)
  (community-id uint))
  (let
    (
      (practice-id (+ (var-get practice-entry-nonce) u1))
      (keeper tx-sender)
    )
    (asserts! (is-community-member keeper community-id) err-not-community-member)
    (asserts! (and (>= access-level ACCESS-PUBLIC) (<= access-level ACCESS-SACRED))
      err-invalid-access-level)
    (map-set practice-entries
      { practice-id: practice-id }
      {
        practice-name: practice-name,
        description: description,
        knowledge-keeper: keeper,
        access-level: access-level,
        seasonal: seasonal,
        documented-at: stacks-block-height,
        community-id: community-id
      }
    )
    (var-set practice-entry-nonce practice-id)
    (ok practice-id)
  )
)

;; Grant access permission to specific member
(define-public (grant-access (entry-id uint) (member principal))
  (let
    (
      (entry (unwrap! (map-get? knowledge-entries { entry-id: entry-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get creator entry)) err-unauthorized)
    (ok (map-set access-permissions
      { entry-id: entry-id, member: member }
      { granted: true, granted-by: tx-sender, granted-at: stacks-block-height }
    ))
  )
)

;; Revoke access permission
(define-public (revoke-access (entry-id uint) (member principal))
  (let
    (
      (entry (unwrap! (map-get? knowledge-entries { entry-id: entry-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get creator entry)) err-unauthorized)
    (ok (map-delete access-permissions { entry-id: entry-id, member: member }))
  )
)

;; Assert intellectual property rights
(define-public (assert-ip-rights
  (entry-id uint)
  (owner-community uint)
  (assertion-text (string-utf8 300)))
  (let
    (
      (entry (unwrap! (map-get? knowledge-entries { entry-id: entry-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get creator entry)) err-unauthorized)
    (asserts! (is-eq (get community-id entry) owner-community) err-unauthorized)
    (ok (map-set ip-assertions
      { entry-id: entry-id }
      {
        owner-community: owner-community,
        assertion-text: assertion-text,
        registered-at: stacks-block-height,
        enforced: true
      }
    ))
  )
)

;; Verify knowledge entry
(define-public (verify-entry (entry-id uint))
  (let
    (
      (entry (unwrap! (map-get? knowledge-entries { entry-id: entry-id }) err-not-found))
    )
    (asserts! (is-community-member tx-sender (get community-id entry)) err-not-community-member)
    (ok (map-set knowledge-entries
      { entry-id: entry-id }
      (merge entry { verified: true })
    ))
  )
)

;; title: knowledge-archival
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

