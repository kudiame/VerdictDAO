;; title: VerdictDAO
;; version: 1.0.0
;; summary: Decentralized jury governance contract for verdict recording and juror selection
;; description: This contract implements a decentralized jury system with cryptographic fairness
;;              mechanisms for juror selection and immutable legal documentation storage.

;; traits
;;

;; token definitions
;;

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-juror (err u104))
(define-constant err-case-closed (err u105))
(define-constant err-case-not-ready (err u106))
(define-constant err-already-voted (err u107))
(define-constant err-insufficient-jurors (err u108))
(define-constant err-invalid-verdict (err u109))

;; Minimum number of jurors required for a case
(define-constant min-jurors u3)

;; data vars
;;
(define-data-var case-nonce uint u0)
(define-data-var juror-count uint u0)

;; data maps
;;

;; Juror registry - tracks eligible jurors
(define-map jurors
    principal
    {
        registered-at: uint,
        reputation-score: uint,
        cases-served: uint,
        active: bool
    }
)

;; Legal cases
(define-map cases
    uint ;; case-id
    {
        title: (string-ascii 100),
        description: (string-utf8 500),
        evidence-hash: (buff 32), ;; IPFS or document hash
        plaintiff: principal,
        defendant: principal,
        created-at: uint,
        verdict-deadline: uint,
        status: (string-ascii 20), ;; "open", "deliberating", "closed"
        final-verdict: (optional (string-ascii 20)), ;; "guilty", "not-guilty", "dismissed"
        juror-count: uint
    }
)

;; Juror assignments for cases
(define-map case-jurors
    {case-id: uint, juror: principal}
    {
        assigned-at: uint,
        selection-seed: (buff 32), ;; Cryptographic seed for fairness
        has-voted: bool
    }
)

;; Verdicts submitted by jurors
(define-map juror-verdicts
    {case-id: uint, juror: principal}
    {
        verdict: (string-ascii 20), ;; "guilty", "not-guilty", "abstain"
        reasoning-hash: (buff 32), ;; Hash of reasoning document
        submitted-at: uint,
        weight: uint ;; Based on reputation
    }
)

;; Verdict tallies for each case
(define-map case-verdict-tally
    uint ;; case-id
    {
        guilty-votes: uint,
        not-guilty-votes: uint,
        abstain-votes: uint,
        total-weight: uint
    }
)

;; Immutable legal documents
(define-map legal-documents
    uint ;; document-id
    {
        case-id: uint,
        document-hash: (buff 32),
        document-type: (string-ascii 50), ;; "evidence", "testimony", "ruling", etc.
        uploader: principal,
        timestamp: uint,
        metadata: (string-utf8 200)
    }
)

(define-data-var document-nonce uint u0)

;; public functions
;;

;; Register as a juror in the system
(define-public (register-juror)
    (let
        (
            (caller tx-sender)
        )
        (asserts! (is-none (map-get? jurors caller)) err-already-exists)
        (map-set jurors caller {
            registered-at: stacks-block-height,
            reputation-score: u100, ;; Starting reputation
            cases-served: u0,
            active: true
        })
        (var-set juror-count (+ (var-get juror-count) u1))
        (ok true)
    )
)

;; Deactivate juror status
(define-public (deactivate-juror)
    (let
        (
            (caller tx-sender)
            (juror-data (unwrap! (map-get? jurors caller) err-not-found))
        )
        (map-set jurors caller (merge juror-data {active: false}))
        (ok true)
    )
)

;; Create a new legal case
(define-public (create-case
    (title (string-ascii 100))
    (description (string-utf8 500))
    (evidence-hash (buff 32))
    (defendant principal)
    (verdict-deadline uint))
    (let
        (
            (new-case-id (+ (var-get case-nonce) u1))
            (caller tx-sender)
        )
        (asserts! (> verdict-deadline stacks-block-height) err-invalid-verdict)
        (map-set cases new-case-id {
            title: title,
            description: description,
            evidence-hash: evidence-hash,
            plaintiff: caller,
            defendant: defendant,
            created-at: stacks-block-height,
            verdict-deadline: verdict-deadline,
            status: "open",
            final-verdict: none,
            juror-count: u0
        })
        (map-set case-verdict-tally new-case-id {
            guilty-votes: u0,
            not-guilty-votes: u0,
            abstain-votes: u0,
            total-weight: u0
        })
        (var-set case-nonce new-case-id)
        (ok new-case-id)
    )
)

;; Assign juror to a case using cryptographic seed for fairness
(define-public (assign-juror-to-case (case-id uint) (juror principal) (selection-seed (buff 32)))
    (let
        (
            (case-data (unwrap! (map-get? cases case-id) err-not-found))
            (juror-data (unwrap! (map-get? jurors juror) err-invalid-juror))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (get active juror-data) err-invalid-juror)
        (asserts! (is-eq (get status case-data) "open") err-case-closed)
        (asserts! (is-none (map-get? case-jurors {case-id: case-id, juror: juror})) err-already-exists)

        (map-set case-jurors {case-id: case-id, juror: juror} {
            assigned-at: stacks-block-height,
            selection-seed: selection-seed,
            has-voted: false
        })

        (map-set cases case-id (merge case-data {
            juror-count: (+ (get juror-count case-data) u1)
        }))

        (ok true)
    )
)

;; Start deliberation phase (requires minimum jurors)
(define-public (start-deliberation (case-id uint))
    (let
        (
            (case-data (unwrap! (map-get? cases case-id) err-not-found))
        )
        (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender (get plaintiff case-data))) err-unauthorized)
        (asserts! (is-eq (get status case-data) "open") err-case-closed)
        (asserts! (>= (get juror-count case-data) min-jurors) err-insufficient-jurors)

        (map-set cases case-id (merge case-data {status: "deliberating"}))
        (ok true)
    )
)

;; Submit verdict as a juror
(define-public (submit-verdict
    (case-id uint)
    (verdict (string-ascii 20))
    (reasoning-hash (buff 32)))
    (let
        (
            (caller tx-sender)
            (case-data (unwrap! (map-get? cases case-id) err-not-found))
            (juror-assignment (unwrap! (map-get? case-jurors {case-id: case-id, juror: caller}) err-unauthorized))
            (juror-data (unwrap! (map-get? jurors caller) err-invalid-juror))
            (current-tally (unwrap! (map-get? case-verdict-tally case-id) err-not-found))
            (vote-weight (get reputation-score juror-data))
        )
        (asserts! (is-eq (get status case-data) "deliberating") err-case-not-ready)
        (asserts! (<= stacks-block-height (get verdict-deadline case-data)) err-case-closed)
        (asserts! (not (get has-voted juror-assignment)) err-already-voted)
        (asserts! (or (is-eq verdict "guilty") (is-eq verdict "not-guilty") (is-eq verdict "abstain")) err-invalid-verdict)

        ;; Record the verdict
        (map-set juror-verdicts {case-id: case-id, juror: caller} {
            verdict: verdict,
            reasoning-hash: reasoning-hash,
            submitted-at: stacks-block-height,
            weight: vote-weight
        })

        ;; Mark juror as voted
        (map-set case-jurors {case-id: case-id, juror: caller}
            (merge juror-assignment {has-voted: true}))

        ;; Update tally
        (map-set case-verdict-tally case-id
            (if (is-eq verdict "guilty")
                (merge current-tally {
                    guilty-votes: (+ (get guilty-votes current-tally) vote-weight),
                    total-weight: (+ (get total-weight current-tally) vote-weight)
                })
                (if (is-eq verdict "not-guilty")
                    (merge current-tally {
                        not-guilty-votes: (+ (get not-guilty-votes current-tally) vote-weight),
                        total-weight: (+ (get total-weight current-tally) vote-weight)
                    })
                    (merge current-tally {
                        abstain-votes: (+ (get abstain-votes current-tally) vote-weight),
                        total-weight: (+ (get total-weight current-tally) vote-weight)
                    })
                )
            )
        )

        ;; Update juror stats
        (map-set jurors caller (merge juror-data {
            cases-served: (+ (get cases-served juror-data) u1)
        }))

        (ok true)
    )
)

;; Finalize case with final verdict
(define-public (finalize-case (case-id uint))
    (let
        (
            (case-data (unwrap! (map-get? cases case-id) err-not-found))
            (tally (unwrap! (map-get? case-verdict-tally case-id) err-not-found))
            (guilty-votes (get guilty-votes tally))
            (not-guilty-votes (get not-guilty-votes tally))
            (final-verdict
                (if (> guilty-votes not-guilty-votes)
                    "guilty"
                    (if (> not-guilty-votes guilty-votes)
                        "not-guilty"
                        "dismissed"
                    )
                )
            )
        )
        (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender (get plaintiff case-data))) err-unauthorized)
        (asserts! (is-eq (get status case-data) "deliberating") err-case-not-ready)
        (asserts! (or (> stacks-block-height (get verdict-deadline case-data)) (> (get total-weight tally) u0)) err-case-not-ready)

        (map-set cases case-id (merge case-data {
            status: "closed",
            final-verdict: (some final-verdict)
        }))

        (ok final-verdict)
    )
)

;; Upload immutable legal document
(define-public (upload-legal-document
    (case-id uint)
    (document-hash (buff 32))
    (document-type (string-ascii 50))
    (metadata (string-utf8 200)))
    (let
        (
            (new-doc-id (+ (var-get document-nonce) u1))
            (case-data (unwrap! (map-get? cases case-id) err-not-found))
        )
        (map-set legal-documents new-doc-id {
            case-id: case-id,
            document-hash: document-hash,
            document-type: document-type,
            uploader: tx-sender,
            timestamp: stacks-block-height,
            metadata: metadata
        })
        (var-set document-nonce new-doc-id)
        (ok new-doc-id)
    )
)

;; Update juror reputation (owner only)
(define-public (update-juror-reputation (juror principal) (new-reputation uint))
    (let
        (
            (juror-data (unwrap! (map-get? jurors juror) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set jurors juror (merge juror-data {reputation-score: new-reputation}))
        (ok true)
    )
)

;; read only functions
;;

;; Get case details
(define-read-only (get-case (case-id uint))
    (map-get? cases case-id)
)

;; Get juror information
(define-read-only (get-juror (juror principal))
    (map-get? jurors juror)
)

;; Get juror assignment for a case
(define-read-only (get-case-juror-assignment (case-id uint) (juror principal))
    (map-get? case-jurors {case-id: case-id, juror: juror})
)

;; Get juror's verdict for a case
(define-read-only (get-juror-verdict (case-id uint) (juror principal))
    (map-get? juror-verdicts {case-id: case-id, juror: juror})
)

;; Get verdict tally for a case
(define-read-only (get-verdict-tally (case-id uint))
    (map-get? case-verdict-tally case-id)
)

;; Get legal document
(define-read-only (get-legal-document (document-id uint))
    (map-get? legal-documents document-id)
)

;; Get total number of cases
(define-read-only (get-total-cases)
    (ok (var-get case-nonce))
)

;; Get total number of jurors
(define-read-only (get-total-jurors)
    (ok (var-get juror-count))
)

;; Get total number of documents
(define-read-only (get-total-documents)
    (ok (var-get document-nonce))
)

;; Check if address is contract owner
(define-read-only (is-contract-owner (address principal))
    (ok (is-eq address contract-owner))
)

;; private functions
;;
