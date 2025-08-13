;; Student Financial Literacy Payment App
;; A smart contract for managing student payments, budgets, and financial literacy tracking

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-insufficient-funds (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-already-exists (err u105))

;; Data Variables
(define-data-var next-student-id uint u1)
(define-data-var next-transaction-id uint u1)
(define-data-var current-timestamp uint u1)

;; Data Maps
;; Student profiles with financial data
(define-map students
    { student-id: uint }
    {
        wallet-address: principal,
        name: (string-ascii 50),
        email: (string-ascii 100),
        balance: uint,
        monthly-budget: uint,
        total-spent: uint,
        literacy-score: uint,
        created-at: uint
    }
)

;; Student authentication mapping
(define-map student-auth
    { wallet-address: principal }
    { student-id: uint }
)

;; Transaction history
(define-map transactions
    { transaction-id: uint }
    {
        student-id: uint,
        transaction-type: (string-ascii 20), ;; "payment", "deposit", "budget-set"
        amount: uint,
        category: (string-ascii 30),
        description: (string-ascii 200),
        timestamp: uint,
        remaining-balance: uint
    }
)

;; Budget categories for financial literacy tracking
(define-map budget-categories
    { student-id: uint, category: (string-ascii 30) }
    { allocated: uint, spent: uint, limit: uint }
)

;; Financial literacy modules completion
(define-map literacy-modules
    { student-id: uint, module-name: (string-ascii 50) }
    { completed: bool, completion-date: uint, score: uint }
)

;; Payment requests (for institutional payments)
(define-map payment-requests
    { request-id: uint }
    {
        from-student: uint,
        to-institution: principal,
        amount: uint,
        purpose: (string-ascii 100),
        status: (string-ascii 20), ;; "pending", "approved", "completed", "rejected"
        created-at: uint
    }
)

(define-data-var next-request-id uint u1)

;; Public Functions

;; Register a new student
(define-public (register-student (name (string-ascii 50)) (email (string-ascii 100)))
    (let
        (
            (student-id (var-get next-student-id))
            (wallet tx-sender)
        )
        ;; Check if student already exists
        (asserts! (is-none (map-get? student-auth { wallet-address: wallet })) err-already-exists)
        
        ;; Create student record
        (map-set students
            { student-id: student-id }
            {
                wallet-address: wallet,
                name: name,
                email: email,
                balance: u0,
                monthly-budget: u0,
                total-spent: u0,
                literacy-score: u0,
                created-at: (get-next-timestamp)
            }
        )
        
        ;; Set authentication mapping
        (map-set student-auth
            { wallet-address: wallet }
            { student-id: student-id }
        )
        
        ;; Increment student ID counter
        (var-set next-student-id (+ student-id u1))
        
        (ok student-id)
    )
)

;; Deposit funds to student account
(define-public (deposit-funds (amount uint))
    (let
        (
            (student-id-response (get-student-id tx-sender))
            (transaction-id (var-get next-transaction-id))
        )
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (is-ok student-id-response) err-not-found)
        
        (let
            (
                (student-id (unwrap! student-id-response err-not-found))
                (student-data (unwrap! (map-get? students { student-id: student-id }) err-not-found))
            )
            
            ;; Update student balance
            (map-set students
                { student-id: student-id }
                (merge student-data { balance: (+ (get balance student-data) amount) })
            )
            
            ;; Record transaction
            (map-set transactions
                { transaction-id: transaction-id }
                {
                    student-id: student-id,
                    transaction-type: "deposit",
                    amount: amount,
                    category: "funding",
                    description: "Account deposit",
                    timestamp: (get-next-timestamp),
                    remaining-balance: (+ (get balance student-data) amount)
                }
            )
            
            (var-set next-transaction-id (+ transaction-id u1))
            (ok transaction-id)
        )
    )
)

;; Make a payment
(define-public (make-payment (amount uint) (category (string-ascii 30)) (description (string-ascii 200)))
    (let
        (
            (student-id-response (get-student-id tx-sender))
            (transaction-id (var-get next-transaction-id))
        )
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (is-ok student-id-response) err-not-found)
        
        (let
            (
                (student-id (unwrap! student-id-response err-not-found))
                (student-data (unwrap! (map-get? students { student-id: student-id }) err-not-found))
            )
            
            ;; Check sufficient balance
            (asserts! (>= (get balance student-data) amount) err-insufficient-funds)
            
            ;; Update student data
            (map-set students
                { student-id: student-id }
                (merge student-data 
                    { 
                        balance: (- (get balance student-data) amount),
                        total-spent: (+ (get total-spent student-data) amount)
                    }
                )
            )
            
            ;; Update category spending
            (update-category-spending student-id category amount)
            
            ;; Record transaction
            (map-set transactions
                { transaction-id: transaction-id }
                {
                    student-id: student-id,
                    transaction-type: "payment",
                    amount: amount,
                    category: category,
                    description: description,
                    timestamp: (get-next-timestamp),
                    remaining-balance: (- (get balance student-data) amount)
                }
            )
            
            (var-set next-transaction-id (+ transaction-id u1))
            (ok transaction-id)
        )
    )
)

;; Set monthly budget
(define-public (set-monthly-budget (budget-amount uint))
    (let
        (
            (student-id-response (get-student-id tx-sender))
        )
        (asserts! (> budget-amount u0) err-invalid-amount)
        (asserts! (is-ok student-id-response) err-not-found)
        
        (let
            (
                (student-id (unwrap! student-id-response err-not-found))
                (student-data (unwrap! (map-get? students { student-id: student-id }) err-not-found))
                (transaction-id (var-get next-transaction-id))
            )
            
            ;; Update monthly budget
            (map-set students
                { student-id: student-id }
                (merge student-data { monthly-budget: budget-amount })
            )
            
            ;; Record budget setting as transaction
            (map-set transactions
                { transaction-id: transaction-id }
                {
                    student-id: student-id,
                    transaction-type: "budget-set",
                    amount: budget-amount,
                    category: "budgeting",
                    description: "Monthly budget updated",
                    timestamp: (get-next-timestamp),
                    remaining-balance: (get balance student-data)
                }
            )
            
            (var-set next-transaction-id (+ transaction-id u1))
            (ok budget-amount)
        )
    )
)

;; Set budget for specific category
(define-public (set-category-budget (category (string-ascii 30)) (limit uint))
    (let
        (
            (student-id-response (get-student-id tx-sender))
        )
        (asserts! (> limit u0) err-invalid-amount)
        (asserts! (is-ok student-id-response) err-not-found)
        
        (let
            (
                (student-id (unwrap! student-id-response err-not-found))
                (current-category (default-to 
                    { allocated: u0, spent: u0, limit: u0 }
                    (map-get? budget-categories { student-id: student-id, category: category })
                ))
            )
            
            (map-set budget-categories
                { student-id: student-id, category: category }
                (merge current-category { limit: limit, allocated: limit })
            )
            
            (ok limit)
        )
    )
)

;; Complete a financial literacy module
(define-public (complete-literacy-module (module-name (string-ascii 50)) (score uint))
    (let
        (
            (student-id-response (get-student-id tx-sender))
        )
        (asserts! (is-ok student-id-response) err-not-found)
        
        (let
            (
                (student-id (unwrap! student-id-response err-not-found))
                (student-data (unwrap! (map-get? students { student-id: student-id }) err-not-found))
            )
            
            ;; Record module completion
            (map-set literacy-modules
                { student-id: student-id, module-name: module-name }
                { completed: true, completion-date: (get-next-timestamp), score: score }
            )
            
            ;; Update overall literacy score (simple average for demo)
            (let
                (
                    (new-literacy-score (/ (+ (get literacy-score student-data) score) u2))
                )
                (map-set students
                    { student-id: student-id }
                    (merge student-data { literacy-score: new-literacy-score })
                )
            )
            
            (ok score)
        )
    )
)

;; Create payment request to institution
(define-public (create-payment-request (to-institution principal) (amount uint) (purpose (string-ascii 100)))
    (let
        (
            (student-id-response (get-student-id tx-sender))
            (request-id (var-get next-request-id))
        )
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (is-ok student-id-response) err-not-found)
        
        (let
            (
                (student-id (unwrap! student-id-response err-not-found))
            )
            
            (map-set payment-requests
                { request-id: request-id }
                {
                    from-student: student-id,
                    to-institution: to-institution,
                    amount: amount,
                    purpose: purpose,
                    status: "pending",
                    created-at: (get-next-timestamp)
                }
            )
            
            (var-set next-request-id (+ request-id u1))
            (ok request-id)
        )
    )
)

;; Private Functions

;; Update category spending
(define-private (update-category-spending (student-id uint) (category (string-ascii 30)) (amount uint))
    (let
        (
            (current-category (default-to 
                { allocated: u0, spent: u0, limit: u0 }
                (map-get? budget-categories { student-id: student-id, category: category })
            ))
        )
        (map-set budget-categories
            { student-id: student-id, category: category }
            (merge current-category { spent: (+ (get spent current-category) amount) })
        )
    )
)

;; Read-only Functions

;; Get student ID from wallet address
(define-read-only (get-student-id (wallet-address principal))
    (match (map-get? student-auth { wallet-address: wallet-address })
        student-auth-data (ok (get student-id student-auth-data))
        (err err-not-found)
    )
)

;; Get student profile
(define-read-only (get-student-profile (student-id uint))
    (map-get? students { student-id: student-id })
)

;; Get transaction details
(define-read-only (get-transaction (transaction-id uint))
    (map-get? transactions { transaction-id: transaction-id })
)

;; Get category budget status
(define-read-only (get-category-budget (student-id uint) (category (string-ascii 30)))
    (map-get? budget-categories { student-id: student-id, category: category })
)

;; Get literacy module status
(define-read-only (get-literacy-module (student-id uint) (module-name (string-ascii 50)))
    (map-get? literacy-modules { student-id: student-id, module-name: module-name })
)

;; Get payment request
(define-read-only (get-payment-request (request-id uint))
    (map-get? payment-requests { request-id: request-id })
)

;; Check if spending is within budget for category
(define-read-only (is-within-category-budget (student-id uint) (category (string-ascii 30)) (additional-amount uint))
    (match (map-get? budget-categories { student-id: student-id, category: category })
        category-data 
            (if (> (get limit category-data) u0)
                (ok (<= (+ (get spent category-data) additional-amount) (get limit category-data)))
                (ok true)
            )
        (ok true) ;; No budget set, allow spending
    )
)

;; Helper function to get next timestamp
(define-private (get-next-timestamp)
    (let
        (
            (current-time (var-get current-timestamp))
        )
        (var-set current-timestamp (+ current-time u1))
        current-time
    )
)
(define-private (min-val (a uint) (b uint))
    (if (<= a b) a b)
)

;; Helper function to get maximum of two values
(define-private (max-val (a uint) (b uint))
    (if (>= a b) a b)
)

;; Get student's financial health score (0-100)
(define-read-only (get-financial-health-score (student-id uint))
    (match (map-get? students { student-id: student-id })
        student-data
            (let
                (
                    (budget-score (if (> (get monthly-budget student-data) u0)
                        (min-val u40 (/ (* (get monthly-budget student-data) u40) (max-val u1 (get total-spent student-data))))
                        u0))
                    (literacy-score (min-val u40 (get literacy-score student-data)))
                    (balance-score (if (> (get balance student-data) u0) u20 u0))
                )
                (ok (+ budget-score literacy-score balance-score))
            )
        (err err-not-found)
    )
)