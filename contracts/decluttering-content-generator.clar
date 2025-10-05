;; Decluttering Content Generator
;; Contract for creating and managing thought leadership content about minimalist living
;; Produces 50 blog posts about owning fewer things with engagement tracking and monetization

;; Constants
(define-constant ERR_NOT_AUTHORIZED u200)
(define-constant ERR_CONTENT_EXISTS u201)
(define-constant ERR_CONTENT_NOT_FOUND u202)
(define-constant ERR_INVALID_TOPIC u203)
(define-constant ERR_INSUFFICIENT_WORDS u204)
(define-constant ERR_DUPLICATE_TITLE u205)
(define-constant ERR_TOPIC_EXHAUSTED u206)
(define-constant MAX_CONTENT_POSTS u50)
(define-constant MIN_WORD_COUNT u300)
(define-constant CONTRACT_OWNER tx-sender)
(define-constant REVENUE_SHARE u80) ;; 80% to creator, 20% to platform

;; Data Structures
(define-map content-posts
  { author: principal, post-id: uint }
  {
    title: (string-ascii 200),
    topic-category: (string-ascii 50),
    content-preview: (string-ascii 500),
    word-count: uint,
    publication-timestamp: uint,
    engagement-score: uint,
    views: uint,
    shares: uint,
    revenue-generated: uint,
    status: (string-ascii 20)
  }
)

(define-map author-profiles
  { author: principal }
  {
    posts-published: uint,
    total-revenue: uint,
    reputation-score: uint,
    specialization: (string-ascii 50),
    last-post-timestamp: uint,
    follower-count: uint,
    verified: bool
  }
)

(define-map content-topics
  { topic: (string-ascii 50) }
  {
    posts-count: uint,
    popularity-score: uint,
    engagement-average: uint,
    revenue-potential: uint,
    trending: bool
  }
)

(define-map post-counter
  { author: principal }
  { next-id: uint }
)

(define-map engagement-metrics
  { post-author: principal, post-id: uint }
  {
    likes: uint,
    comments: uint,
    bookmarks: uint,
    reading-time: uint,
    completion-rate: uint
  }
)

(define-map content-templates
  { template-id: uint }
  {
    template-name: (string-ascii 100),
    structure: (string-ascii 300),
    target-audience: (string-ascii 50),
    effectiveness-score: uint
  }
)

;; Data Variables
(define-data-var total-posts uint u0)
(define-data-var platform-revenue uint u0)
(define-data-var next-template-id uint u1)
(define-data-var content-fee uint u10000) ;; 0.01 STX

;; Private Functions
(define-private (get-next-post-id (author principal))
  (match (map-get? post-counter { author: author })
    counter (get next-id counter)
    u1
  )
)

(define-private (increment-post-counter (author principal))
  (let ((current-id (get-next-post-id author)))
    (map-set post-counter
      { author: author }
      { next-id: (+ current-id u1) }
    )
    current-id
  )
)

(define-private (calculate-engagement-score 
  (views uint)
  (shares uint)
  (likes uint)
  (comments uint)
)
  (let (
    (view-score (/ views u10))
    (share-score (* shares u5))
    (like-score (* likes u2))
    (comment-score (* comments u3))
  )
    (+ view-score share-score like-score comment-score)
  )
)

(define-private (determine-content-quality (word-count uint) (engagement uint))
  (let (
    (length-score (if (>= word-count u800) u30 u15))
    (engagement-score (if (>= engagement u100) u40 u20))
    (bonus-score (if (and (>= word-count u1200) (>= engagement u200)) u30 u0))
  )
    (+ length-score engagement-score bonus-score)
  )
)

(define-private (calculate-revenue-share (total-revenue uint) (author-share uint))
  (let (
    (author-amount (* total-revenue (/ author-share u100)))
    (platform-amount (- total-revenue author-amount))
  )
    { author-revenue: author-amount, platform-revenue: platform-amount }
  )
)

(define-private (update-author-stats (author principal))
  (let (
    (current-profile (default-to
      { posts-published: u0, total-revenue: u0, reputation-score: u0, specialization: "general", 
        last-post-timestamp: u0, follower-count: u0, verified: false }
      (map-get? author-profiles { author: author })
    ))
    (new-post-count (+ (get posts-published current-profile) u1))
    (new-reputation (+ (get reputation-score current-profile) u10))
  )
    (map-set author-profiles
      { author: author }
      (merge current-profile {
        posts-published: new-post-count,
        reputation-score: new-reputation,
        last-post-timestamp: stacks-block-height
      })
    )
  )
)

(define-private (update-topic-popularity (topic (string-ascii 50)))
  (let (
    (current-topic (default-to
      { posts-count: u0, popularity-score: u0, engagement-average: u0, revenue-potential: u0, trending: false }
      (map-get? content-topics { topic: topic })
    ))
    (new-count (+ (get posts-count current-topic) u1))
    (popularity-boost (+ (get popularity-score current-topic) u5))
  )
    (map-set content-topics
      { topic: topic }
      (merge current-topic {
        posts-count: new-count,
        popularity-score: popularity-boost,
        trending: (>= popularity-boost u50)
      })
    )
  )
)

(define-private (validate-topic (topic (string-ascii 50)))
  (or 
    (is-eq topic "minimalism-philosophy")
    (is-eq topic "decluttering-methods")
    (is-eq topic "mindful-consumption")
    (is-eq topic "sustainability")
    (is-eq topic "digital-minimalism")
    (is-eq topic "lifestyle-design")
    (is-eq topic "authentic-living")
  )
)

;; Public Functions

;; Initialize content template
(define-public (create-template 
  (template-name (string-ascii 100))
  (structure (string-ascii 300))
  (target-audience (string-ascii 50))
)
  (let ((template-id (var-get next-template-id)))
    (asserts! (is-eq tx-sender CONTRACT_OWNER) (err ERR_NOT_AUTHORIZED))
    
    (map-set content-templates
      { template-id: template-id }
      {
        template-name: template-name,
        structure: structure,
        target-audience: target-audience,
        effectiveness-score: u75
      }
    )
    
    (var-set next-template-id (+ template-id u1))
    (ok template-id)
  )
)

;; Create new minimalist content
(define-public (create-content
  (title (string-ascii 200))
  (topic-category (string-ascii 50))
  (content-preview (string-ascii 500))
  (word-count uint)
)
  (let (
    (post-id (increment-post-counter tx-sender))
    (author-posts (default-to u0 
      (get posts-published (map-get? author-profiles { author: tx-sender }))
    ))
  )
    (asserts! (< author-posts MAX_CONTENT_POSTS) (err ERR_TOPIC_EXHAUSTED))
    (asserts! (>= word-count MIN_WORD_COUNT) (err ERR_INSUFFICIENT_WORDS))
    (asserts! (validate-topic topic-category) (err ERR_INVALID_TOPIC))
    
    ;; Charge content creation fee
    (try! (stx-transfer? (var-get content-fee) tx-sender CONTRACT_OWNER))
    
    (map-set content-posts
      { author: tx-sender, post-id: post-id }
      {
        title: title,
        topic-category: topic-category,
        content-preview: content-preview,
        word-count: word-count,
        publication-timestamp: stacks-block-height,
        engagement-score: u0,
        views: u0,
        shares: u0,
        revenue-generated: u0,
        status: "draft"
      }
    )
    
    (update-author-stats tx-sender)
    (update-topic-popularity topic-category)
    (var-set total-posts (+ (var-get total-posts) u1))
    
    (ok post-id)
  )
)

;; Publish content post
(define-public (publish-post (post-id uint))
  (let (
    (post-key { author: tx-sender, post-id: post-id })
    (post-data (unwrap! (map-get? content-posts post-key) (err ERR_CONTENT_NOT_FOUND)))
  )
    (asserts! (is-eq (get status post-data) "draft") (err ERR_NOT_AUTHORIZED))
    
    (map-set content-posts
      post-key
      (merge post-data { status: "published" })
    )
    
    (ok true)
  )
)

;; Track engagement metrics
(define-public (track-engagement
  (post-author principal)
  (post-id uint)
  (interaction-type (string-ascii 20))
)
  (let (
    (post-key { author: post-author, post-id: post-id })
    (post-data (unwrap! (map-get? content-posts post-key) (err ERR_CONTENT_NOT_FOUND)))
    (current-engagement (default-to
      { likes: u0, comments: u0, bookmarks: u0, reading-time: u0, completion-rate: u0 }
      (map-get? engagement-metrics { post-author: post-author, post-id: post-id })
    ))
  )
    (let (
      (updated-engagement 
        (if (is-eq interaction-type "like")
          (merge current-engagement { likes: (+ (get likes current-engagement) u1) })
          (if (is-eq interaction-type "comment")
            (merge current-engagement { comments: (+ (get comments current-engagement) u1) })
            (if (is-eq interaction-type "view")
              (merge current-engagement { reading-time: (+ (get reading-time current-engagement) u1) })
              current-engagement
            )
          )
        )
      )
      (new-views (if (is-eq interaction-type "view") (+ (get views post-data) u1) (get views post-data)))
      (new-shares (if (is-eq interaction-type "share") (+ (get shares post-data) u1) (get shares post-data)))
      (engagement-score (calculate-engagement-score new-views new-shares (get likes updated-engagement) (get comments updated-engagement)))
    )
      (map-set engagement-metrics
        { post-author: post-author, post-id: post-id }
        updated-engagement
      )
      
      (map-set content-posts
        post-key
        (merge post-data {
          views: new-views,
          shares: new-shares,
          engagement-score: engagement-score
        })
      )
      
      (ok true)
    )
  )
)

;; Calculate and distribute content revenue
(define-public (calculate-revenue (post-author principal) (post-id uint) (revenue-amount uint))
  (let (
    (post-key { author: post-author, post-id: post-id })
    (post-data (unwrap! (map-get? content-posts post-key) (err ERR_CONTENT_NOT_FOUND)))
    (revenue-split (calculate-revenue-share revenue-amount REVENUE_SHARE))
    (author-profile (default-to
      { posts-published: u0, total-revenue: u0, reputation-score: u0, specialization: "general", 
        last-post-timestamp: u0, follower-count: u0, verified: false }
      (map-get? author-profiles { author: post-author })
    ))
  )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) (err ERR_NOT_AUTHORIZED))
    
    ;; Update post revenue
    (map-set content-posts
      post-key
      (merge post-data { revenue-generated: (+ (get revenue-generated post-data) revenue-amount) })
    )
    
    ;; Update author total revenue
    (map-set author-profiles
      { author: post-author }
      (merge author-profile { total-revenue: (+ (get total-revenue author-profile) (get author-revenue revenue-split)) })
    )
    
    ;; Update platform revenue
    (var-set platform-revenue (+ (var-get platform-revenue) (get platform-revenue revenue-split)))
    
    (ok revenue-split)
  )
)

;; Read-only Functions

;; Get content post details
(define-read-only (get-content-post (author principal) (post-id uint))
  (map-get? content-posts { author: author, post-id: post-id })
)

;; Get author profile
(define-read-only (get-author-profile (author principal))
  (map-get? author-profiles { author: author })
)

;; Get topic statistics
(define-read-only (get-topic-stats (topic (string-ascii 50)))
  (map-get? content-topics { topic: topic })
)

;; Get engagement metrics for a post
(define-read-only (get-engagement-metrics (post-author principal) (post-id uint))
  (map-get? engagement-metrics { post-author: post-author, post-id: post-id })
)

;; Get content template
(define-read-only (get-template (template-id uint))
  (map-get? content-templates { template-id: template-id })
)

;; Get platform statistics
(define-read-only (get-platform-content-stats)
  {
    total-posts: (var-get total-posts),
    platform-revenue: (var-get platform-revenue),
    content-fee: (var-get content-fee)
  }
)

;; Calculate author performance score
(define-read-only (calculate-author-performance (author principal))
  (let (
    (profile (default-to
      { posts-published: u0, total-revenue: u0, reputation-score: u0, specialization: "general", 
        last-post-timestamp: u0, follower-count: u0, verified: false }
      (map-get? author-profiles { author: author })
    ))
    (posts-score (* (get posts-published profile) u5))
    (revenue-score (/ (get total-revenue profile) u1000))
    (reputation-score (get reputation-score profile))
  )
    (+ posts-score revenue-score reputation-score)
  )
)

;; Admin functions
(define-public (update-content-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) (err ERR_NOT_AUTHORIZED))
    (ok (var-set content-fee new-fee))
  )
)

;; Verify author status
(define-public (verify-author (author principal))
  (let (
    (author-profile (unwrap! (map-get? author-profiles { author: author }) (err ERR_CONTENT_NOT_FOUND)))
  )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) (err ERR_NOT_AUTHORIZED))
    
    (map-set author-profiles
      { author: author }
      (merge author-profile { verified: true, reputation-score: (+ (get reputation-score author-profile) u50) })
    )
    
    (ok true)
  )
)

