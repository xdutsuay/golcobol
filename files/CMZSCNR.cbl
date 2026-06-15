      *================================================================*
      * PROGRAM:    CMZSCNR                                            *
      * AUTHOR:     KAUSTUBH TRIPATHI                                  *
      * DATE:       2026-06-10                                         *
      *                                                                *
      * PURPOSE:    CHANGEMAN ZMF CODEBASE SCANNER FOR GITHUB          *
      *             MIGRATION. SCANS ALL PACKAGES/COMPONENTS IN ZMF    *
      *             REFLECTIVE WORKSPACE VIA SERNET XML SERVICES,      *
      *             CATEGORISES COMPONENTS BY TYPE, EXTRACTS CALL/COPY *
      *             DEPENDENCIES, AND OUTPUTS A GRAPHVIZ DOT FILE FOR  *
      *             DEPENDENCY GRAPH VISUALISATION (GRAPHIFY-READY).   *
      *                                                                *
      * INVOCATION: BATCH JCL (SEE CMZSCNR.JCL)                       *
      *                                                                *
      * INPUT:      SYSIN   - SCANNER CONTROL PARAMETERS               *
      *             ZMFCONN - SERNET CONNECTION CONFIG (LRECL=80)      *
      *                                                                *
      * OUTPUT:     RPTCAT  - COMPONENT CATEGORISATION REPORT          *
      *             DOTFILE - GRAPHVIZ DOT DEPENDENCY GRAPH            *
      *             JSONOUT - JSON COMPONENT MANIFEST (GITHUB READY)   *
      *             SYSOUT  - CONSOLE MESSAGES                         *
      *                                                                *
      * ABEND CODES:                                                   *
      *   U1000 - SERNET CONNECTION FAILED                             *
      *   U1001 - INVALID PARMS                                        *
      *   U1002 - PACKAGE LIST RETRIEVAL FAILED                        *
      *   U1003 - COMPONENT SCAN OVERFLOW                              *
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID.    CMZSCNR.
       AUTHOR.        KAUSTUBH TRIPATHI.
       DATE-WRITTEN.  2026-06-10.
       DATE-COMPILED.

       ENVIRONMENT DIVISION.
       CONFIGURATION SECTION.
       SOURCE-COMPUTER. IBM-ZOS.
       OBJECT-COMPUTER. IBM-ZOS.

       INPUT-OUTPUT SECTION.
       FILE-CONTROL.

           SELECT SYSIN-FILE
               ASSIGN TO SYSIN
               ORGANIZATION IS SEQUENTIAL
               ACCESS MODE IS SEQUENTIAL
               FILE STATUS IS WS-SYSIN-STATUS.

           SELECT ZMFCONN-FILE
               ASSIGN TO ZMFCONN
               ORGANIZATION IS SEQUENTIAL
               ACCESS MODE IS SEQUENTIAL
               FILE STATUS IS WS-ZMFCONN-STATUS.

           SELECT RPTCAT-FILE
               ASSIGN TO RPTCAT
               ORGANIZATION IS SEQUENTIAL
               ACCESS MODE IS SEQUENTIAL
               FILE STATUS IS WS-RPTCAT-STATUS.

           SELECT DOTFILE-FILE
               ASSIGN TO DOTFILE
               ORGANIZATION IS SEQUENTIAL
               ACCESS MODE IS SEQUENTIAL
               FILE STATUS IS WS-DOTFILE-STATUS.

           SELECT JSONOUT-FILE
               ASSIGN TO JSONOUT
               ORGANIZATION IS SEQUENTIAL
               ACCESS MODE IS SEQUENTIAL
               FILE STATUS IS WS-JSONOUT-STATUS.

           SELECT WORK-VSAM
               ASSIGN TO WRKVSAM
               ORGANIZATION IS INDEXED
               ACCESS MODE IS DYNAMIC
               RECORD KEY IS WV-COMP-KEY
               ALTERNATE RECORD KEY IS WV-PKG-KEY
                   WITH DUPLICATES
               FILE STATUS IS WS-VSAM-STATUS.

       DATA DIVISION.
       FILE SECTION.

      *----------------------------------------------------------------*
      * SYSIN - CONTROL PARAMETERS                                     *
      *----------------------------------------------------------------*
       FD  SYSIN-FILE
           RECORDING MODE IS F
           BLOCK CONTAINS 0 RECORDS
           RECORD CONTAINS 80 CHARACTERS.
       01  SYSIN-REC              PIC X(80).

      *----------------------------------------------------------------*
      * ZMFCONN - SERNET CONNECTION CONFIG                             *
      *----------------------------------------------------------------*
       FD  ZMFCONN-FILE
           RECORDING MODE IS F
           BLOCK CONTAINS 0 RECORDS
           RECORD CONTAINS 80 CHARACTERS.
       01  ZMFCONN-REC            PIC X(80).

      *----------------------------------------------------------------*
      * RPTCAT - CATEGORISATION REPORT                                 *
      *----------------------------------------------------------------*
       FD  RPTCAT-FILE
           RECORDING MODE IS F
           BLOCK CONTAINS 0 RECORDS
           RECORD CONTAINS 133 CHARACTERS.
       01  RPTCAT-REC             PIC X(133).

      *----------------------------------------------------------------*
      * DOTFILE - GRAPHVIZ DOT OUTPUT                                  *
      *----------------------------------------------------------------*
       FD  DOTFILE-FILE
           RECORDING MODE IS F
           BLOCK CONTAINS 0 RECORDS
           RECORD CONTAINS 200 CHARACTERS.
       01  DOTFILE-REC            PIC X(200).

      *----------------------------------------------------------------*
      * JSONOUT - JSON MANIFEST OUTPUT                                 *
      *----------------------------------------------------------------*
       FD  JSONOUT-FILE
           RECORDING MODE IS F
           BLOCK CONTAINS 0 RECORDS
           RECORD CONTAINS 200 CHARACTERS.
       01  JSONOUT-REC            PIC X(200).

      *----------------------------------------------------------------*
      * WORK VSAM KSDS - IN-MEMORY COMPONENT STORE                    *
      *----------------------------------------------------------------*
       FD  WORK-VSAM.
       01  WORK-VSAM-REC.
           05  WV-COMP-KEY        PIC X(44).
               88  WV-KEY-SPACES  VALUE SPACES.
           05  WV-PKG-KEY         PIC X(10).
           05  WV-COMP-NAME       PIC X(8).
           05  WV-COMP-TYPE       PIC X(3).
               88  WV-IS-COBOL    VALUE 'COB'.
               88  WV-IS-COPY     VALUE 'CPY'.
               88  WV-IS-JCL      VALUE 'JCL'.
               88  WV-IS-PROC     VALUE 'PRC'.
               88  WV-IS-PLI      VALUE 'PLI'.
               88  WV-IS-ASM      VALUE 'ASM'.
               88  WV-IS-REXX     VALUE 'REX'.
               88  WV-IS-CLIST    VALUE 'CLT'.
               88  WV-IS-OTHER    VALUE 'OTH'.
           05  WV-COMP-CATEGORY   PIC X(20).
           05  WV-COMP-PACKAGE    PIC X(10).
           05  WV-COMP-STATUS     PIC X(10).
           05  WV-DEP-COUNT       PIC S9(4) COMP.
           05  WV-GITHUB-PATH     PIC X(80).
           05  WV-SCAN-FLAG       PIC X(1).
               88  WV-SCANNED     VALUE 'Y'.
               88  WV-PENDING     VALUE 'N'.
           05  FILLER             PIC X(58).

       WORKING-STORAGE SECTION.

      *----------------------------------------------------------------*
      * FILE STATUS                                                     *
      *----------------------------------------------------------------*
       01  WS-FILE-STATUSES.
           05  WS-SYSIN-STATUS    PIC XX VALUE SPACES.
           05  WS-ZMFCONN-STATUS  PIC XX VALUE SPACES.
           05  WS-RPTCAT-STATUS   PIC XX VALUE SPACES.
           05  WS-DOTFILE-STATUS  PIC XX VALUE SPACES.
           05  WS-JSONOUT-STATUS  PIC XX VALUE SPACES.
           05  WS-VSAM-STATUS     PIC XX VALUE SPACES.

      *----------------------------------------------------------------*
      * CONTROL PARAMETERS (FROM SYSIN)                                *
      *----------------------------------------------------------------*
       01  WS-PARMS.
           05  WS-PARM-APPL       PIC X(4)  VALUE SPACES.
           05  WS-PARM-SUBSYS     PIC X(4)  VALUE SPACES.
           05  WS-PARM-PKG-FROM   PIC 9(10) VALUE ZEROES.
           05  WS-PARM-PKG-TO     PIC 9(10) VALUE ZEROES.
           05  WS-PARM-SCAN-DEPS  PIC X(1)  VALUE 'Y'.
           05  WS-PARM-DOT-OUT    PIC X(1)  VALUE 'Y'.
           05  WS-PARM-JSON-OUT   PIC X(1)  VALUE 'Y'.
           05  WS-PARM-MAX-DEPTH  PIC 9(2)  VALUE 05.
           05  WS-PARM-FILTER-STS PIC X(10) VALUE 'ALL       '.

      *----------------------------------------------------------------*
      * SERNET CONNECTION PARAMETERS                                   *
      *----------------------------------------------------------------*
       01  WS-CONN.
           05  WS-CONN-LPAR       PIC X(8)  VALUE SPACES.
           05  WS-CONN-PORT       PIC 9(5)  VALUE ZEROES.
           05  WS-CONN-USERID     PIC X(8)  VALUE SPACES.
           05  WS-CONN-PASSWD     PIC X(8)  VALUE SPACES.
           05  WS-CONN-APPL       PIC X(4)  VALUE SPACES.
           05  WS-CONN-HANDLE     PIC X(8)  VALUE SPACES.
           05  WS-CONN-ACTIVE     PIC X(1)  VALUE 'N'.
               88  WS-CONNECTED   VALUE 'Y'.

      *----------------------------------------------------------------*
      * SERNET XML REQUEST/RESPONSE BUFFERS                            *
      *----------------------------------------------------------------*
       01  WS-XML-REQUEST         PIC X(4096) VALUE SPACES.
       01  WS-XML-RESPONSE        PIC X(32768) VALUE SPACES.
       01  WS-XML-RC              PIC S9(8) COMP VALUE ZEROES.
       01  WS-XML-REASON          PIC X(256) VALUE SPACES.

      *----------------------------------------------------------------*
      * COMPONENT TABLE (EXPANDABLE VIA VSAM OVERFLOW)                *
      *----------------------------------------------------------------*
       01  WS-COMP-TABLE.
           05  WS-COMP-MAX        PIC S9(8) COMP VALUE 50000.
           05  WS-COMP-COUNT      PIC S9(8) COMP VALUE ZEROES.
           05  WS-COMP-ENTRY      OCCURS 50000 TIMES
                                  INDEXED BY WS-COMP-IDX.
               10  WCE-NAME       PIC X(8).
               10  WCE-TYPE       PIC X(3).
               10  WCE-PACKAGE    PIC X(10).
               10  WCE-STATUS     PIC X(10).
               10  WCE-CATEGORY   PIC X(20).
               10  WCE-GITHUB-DIR PIC X(60).
               10  WCE-DEP-START  PIC S9(8) COMP.
               10  WCE-DEP-END    PIC S9(8) COMP.

      *----------------------------------------------------------------*
      * DEPENDENCY TABLE                                               *
      *----------------------------------------------------------------*
       01  WS-DEP-TABLE.
           05  WS-DEP-MAX         PIC S9(8) COMP VALUE 200000.
           05  WS-DEP-COUNT       PIC S9(8) COMP VALUE ZEROES.
           05  WS-DEP-ENTRY       OCCURS 200000 TIMES
                                  INDEXED BY WS-DEP-IDX.
               10  WDE-FROM-NAME  PIC X(8).
               10  WDE-FROM-TYPE  PIC X(3).
               10  WDE-TO-NAME    PIC X(8).
               10  WDE-TO-TYPE    PIC X(3).
               10  WDE-DEP-TYPE   PIC X(6).
                   88  WDE-IS-CALL    VALUE 'CALL  '.
                   88  WDE-IS-COPY    VALUE 'COPY  '.
                   88  WDE-IS-EXEC    VALUE 'EXEC  '.
                   88  WDE-IS-STEPLIB VALUE 'STEPLIB'.

      *----------------------------------------------------------------*
      * CATEGORY COUNTERS                                              *
      *----------------------------------------------------------------*
       01  WS-CATEGORY-COUNTERS.
           05  WS-CNT-COBOL       PIC S9(8) COMP VALUE ZEROES.
           05  WS-CNT-COPY        PIC S9(8) COMP VALUE ZEROES.
           05  WS-CNT-JCL         PIC S9(8) COMP VALUE ZEROES.
           05  WS-CNT-PROC        PIC S9(8) COMP VALUE ZEROES.
           05  WS-CNT-PLI         PIC S9(8) COMP VALUE ZEROES.
           05  WS-CNT-ASM         PIC S9(8) COMP VALUE ZEROES.
           05  WS-CNT-REXX        PIC S9(8) COMP VALUE ZEROES.
           05  WS-CNT-CLIST       PIC S9(8) COMP VALUE ZEROES.
           05  WS-CNT-OTHER       PIC S9(8) COMP VALUE ZEROES.
           05  WS-CNT-TOTAL       PIC S9(8) COMP VALUE ZEROES.
           05  WS-CNT-DEPS        PIC S9(8) COMP VALUE ZEROES.

      *----------------------------------------------------------------*
      * GITHUB CATEGORY MAPPING TABLE                                  *
      *----------------------------------------------------------------*
       01  WS-GH-MAP-TABLE.
           05  WS-GH-MAP          OCCURS 9 TIMES.
               10  WGM-TYPE       PIC X(3).
               10  WGM-CATEGORY   PIC X(20).
               10  WGM-GITHUB-DIR PIC X(60).
           05  WS-GH-MAP-COUNT    PIC 9(2) VALUE 9.

      *----------------------------------------------------------------*
      * WORK AREAS                                                     *
      *----------------------------------------------------------------*
       01  WS-WORK-AREAS.
           05  WS-CURR-LINE       PIC X(80) VALUE SPACES.
           05  WS-KEYWORD         PIC X(20) VALUE SPACES.
           05  WS-KEYWORD-VAL     PIC X(56) VALUE SPACES.
           05  WS-COMP-NAME-W     PIC X(8)  VALUE SPACES.
           05  WS-COMP-TYPE-W     PIC X(3)  VALUE SPACES.
           05  WS-TEMP-PACKAGE    PIC X(10) VALUE SPACES.
           05  WS-TEMP-STATUS     PIC X(10) VALUE SPACES.
           05  WS-TEMP-STR        PIC X(200) VALUE SPACES.
           05  WS-TEMP-INT        PIC S9(8) COMP VALUE ZEROES.
           05  WS-SCAN-DEPTH      PIC 9(2)  VALUE ZEROES.
           05  WS-PARSE-POS       PIC S9(8) COMP VALUE ZEROES.
           05  WS-PKG-NUM-WORK    PIC 9(10) VALUE ZEROES.

      *----------------------------------------------------------------*
      * REPORT LINE WORK AREAS                                         *
      *----------------------------------------------------------------*
       01  WS-RPT-LINE            PIC X(133) VALUE SPACES.
       01  WS-DOT-LINE            PIC X(200) VALUE SPACES.
       01  WS-JSON-LINE           PIC X(200) VALUE SPACES.
       01  WS-JSON-PTR            PIC S9(4) COMP VALUE 1.
       01  WS-NUM-EDIT            PIC Z(7)9.
       01  WS-CNT-EMIT-KEY        PIC X(16) VALUE SPACES.
       01  WS-CNT-EMIT-VAL        PIC S9(8) COMP VALUE ZEROES.
       01  WS-CNT-EMIT-FIRST      PIC X(1)  VALUE 'N'.

      *----------------------------------------------------------------*
      * DATE/TIME                                                      *
      *----------------------------------------------------------------*
       01  WS-DATETIME.
           05  WS-DATE            PIC X(10) VALUE SPACES.
           05  WS-TIME            PIC X(8)  VALUE SPACES.
           05  WS-DATE-INT.
               10  WS-YEAR        PIC 9(4).
               10  WS-MONTH       PIC 9(2).
               10  WS-DAY         PIC 9(2).

      *----------------------------------------------------------------*
      * RETURN CODE                                                    *
      *----------------------------------------------------------------*
       01  WS-RETURN-CODE         PIC S9(8) COMP VALUE ZEROES.
       01  WS-ABEND-CODE          PIC 9(4)  VALUE ZEROES.

      *----------------------------------------------------------------*
      * FLAGS                                                          *
      *----------------------------------------------------------------*
       01  WS-FLAGS.
           05  WS-EOF-SYSIN       PIC X(1) VALUE 'N'.
               88  WS-SYSIN-EOF   VALUE 'Y'.
           05  WS-EOF-ZMFCONN     PIC X(1) VALUE 'N'.
               88  WS-ZMFCONN-EOF VALUE 'Y'.
           05  WS-FIRST-COMP      PIC X(1) VALUE 'Y'.
           05  WS-DOT-STARTED     PIC X(1) VALUE 'N'.
           05  WS-JSON-STARTED    PIC X(1) VALUE 'N'.

      *----------------------------------------------------------------*
      * SERNET LINKAGE COPYBOOK (INLINE DEFINITION)                   *
      * IN PRODUCTION: COPY SERXMLRQ FROM YOUR COPYLIB                *
      *----------------------------------------------------------------*
       01  WS-SERNET-PLIST.
           05  SER-FUNCTION       PIC X(8).
           05  SER-APPL           PIC X(4).
           05  SER-USERID         PIC X(8).
           05  SER-PASSWORD       PIC X(8).
           05  SER-HOST           PIC X(64).
           05  SER-PORT           PIC 9(5).
           05  SER-RC             PIC S9(8) COMP.
           05  SER-REASON         PIC X(256).
           05  SER-REQUEST-PTR    POINTER.
           05  SER-REQUEST-LEN    PIC S9(8) COMP.
           05  SER-RESPONSE-PTR   POINTER.
           05  SER-RESPONSE-LEN   PIC S9(8) COMP.
           05  SER-HANDLE         PIC X(8).

       LINKAGE SECTION.
       01  DFHCOMMAREA            PIC X(1).

      *================================================================*
       PROCEDURE DIVISION.
      *================================================================*

      *----------------------------------------------------------------*
       000-MAIN.
      *----------------------------------------------------------------*
           PERFORM 100-INITIALISE
           PERFORM 200-READ-PARMS
           PERFORM 300-CONNECT-ZMF
           PERFORM 400-SCAN-PACKAGES
           PERFORM 500-BUILD-DEPENDENCY-GRAPH
           PERFORM 600-CATEGORISE-COMPONENTS
           PERFORM 700-WRITE-REPORTS
           PERFORM 800-WRITE-DOT-GRAPH
           PERFORM 900-WRITE-JSON-MANIFEST
           PERFORM 999-TERMINATE
           STOP RUN.

      *----------------------------------------------------------------*
       100-INITIALISE.
      *----------------------------------------------------------------*
           DISPLAY '** CMZSCNR - CHANGEMAN ZMF SCANNER STARTING **'
           DISPLAY '** VERSION 1.0.0 - ZMF GITHUB MIGRATION TOOL **'

           MOVE FUNCTION CURRENT-DATE TO WS-DATETIME

           OPEN INPUT  SYSIN-FILE
           IF WS-SYSIN-STATUS NOT = '00'
               DISPLAY 'SYSIN OPEN FAILED: ' WS-SYSIN-STATUS
               MOVE 1001 TO WS-ABEND-CODE
               PERFORM 990-ABEND
           END-IF

           OPEN INPUT  ZMFCONN-FILE
           IF WS-ZMFCONN-STATUS NOT = '00'
               DISPLAY 'ZMFCONN OPEN FAILED: ' WS-ZMFCONN-STATUS
               MOVE 1001 TO WS-ABEND-CODE
               PERFORM 990-ABEND
           END-IF

           OPEN OUTPUT RPTCAT-FILE
           OPEN OUTPUT DOTFILE-FILE
           OPEN OUTPUT JSONOUT-FILE

           PERFORM 110-INIT-GH-MAP-TABLE
           DISPLAY '** INITIALISATION COMPLETE **'.

      *----------------------------------------------------------------*
       110-INIT-GH-MAP-TABLE.
      *----------------------------------------------------------------*
      *    MAP ZMF COMPONENT TYPES TO GITHUB DIRECTORY STRUCTURE       *
      *----------------------------------------------------------------*
           MOVE 'COB' TO WGM-TYPE(1)
           MOVE 'COBOL PROGRAM       ' TO WGM-CATEGORY(1)
           MOVE 'src/cobol/programs                         '
               TO WGM-GITHUB-DIR(1)

           MOVE 'CPY' TO WGM-TYPE(2)
           MOVE 'COPYBOOK            ' TO WGM-CATEGORY(2)
           MOVE 'src/cobol/copybooks                        '
               TO WGM-GITHUB-DIR(2)

           MOVE 'JCL' TO WGM-TYPE(3)
           MOVE 'JCL JOB             ' TO WGM-CATEGORY(3)
           MOVE 'jcl/jobs                                   '
               TO WGM-GITHUB-DIR(3)

           MOVE 'PRC' TO WGM-TYPE(4)
           MOVE 'JCL PROC            ' TO WGM-CATEGORY(4)
           MOVE 'jcl/procs                                  '
               TO WGM-GITHUB-DIR(4)

           MOVE 'PLI' TO WGM-TYPE(5)
           MOVE 'PL/I PROGRAM        ' TO WGM-CATEGORY(5)
           MOVE 'src/pli/programs                           '
               TO WGM-GITHUB-DIR(5)

           MOVE 'ASM' TO WGM-TYPE(6)
           MOVE 'ASSEMBLER           ' TO WGM-CATEGORY(6)
           MOVE 'src/assembler                              '
               TO WGM-GITHUB-DIR(6)

           MOVE 'REX' TO WGM-TYPE(7)
           MOVE 'REXX SCRIPT         ' TO WGM-CATEGORY(7)
           MOVE 'src/rexx                                   '
               TO WGM-GITHUB-DIR(7)

           MOVE 'CLT' TO WGM-TYPE(8)
           MOVE 'CLIST               ' TO WGM-CATEGORY(8)
           MOVE 'src/clist                                  '
               TO WGM-GITHUB-DIR(8)

           MOVE 'OTH' TO WGM-TYPE(9)
           MOVE 'OTHER/BINARY        ' TO WGM-CATEGORY(9)
           MOVE 'other                                      '
               TO WGM-GITHUB-DIR(9).

      *----------------------------------------------------------------*
       200-READ-PARMS.
      *----------------------------------------------------------------*
           DISPLAY '** READING CONTROL PARAMETERS **'

           PERFORM UNTIL WS-SYSIN-EOF
               READ SYSIN-FILE INTO WS-CURR-LINE
                   AT END MOVE 'Y' TO WS-EOF-SYSIN
                   NOT AT END
                       PERFORM 210-PARSE-PARM-LINE
               END-READ
           END-PERFORM

           PERFORM UNTIL WS-ZMFCONN-EOF
               READ ZMFCONN-FILE INTO WS-CURR-LINE
                   AT END MOVE 'Y' TO WS-EOF-ZMFCONN
                   NOT AT END
                       PERFORM 220-PARSE-CONN-LINE
               END-READ
           END-PERFORM

           PERFORM 230-VALIDATE-PARMS.

      *----------------------------------------------------------------*
       210-PARSE-PARM-LINE.
      *----------------------------------------------------------------*
      *    FORMAT: KEYWORD=VALUE (COLS 1-80, COMMENT WITH *)           *
      *----------------------------------------------------------------*
           IF WS-CURR-LINE(1:1) = '*' OR
              WS-CURR-LINE = SPACES
               NEXT SENTENCE
           ELSE
               UNSTRING WS-CURR-LINE DELIMITED BY '='
                   INTO WS-KEYWORD WS-KEYWORD-VAL
               END-UNSTRING

               EVALUATE TRUE
                   WHEN WS-KEYWORD = 'APPL    '
                       MOVE WS-KEYWORD-VAL(1:4) TO WS-PARM-APPL
                   WHEN WS-KEYWORD = 'SUBSYS  '
                       MOVE WS-KEYWORD-VAL(1:4) TO WS-PARM-SUBSYS
                   WHEN WS-KEYWORD = 'PKGFROM '
                       MOVE FUNCTION NUMVAL(WS-KEYWORD-VAL)
                           TO WS-PARM-PKG-FROM
                   WHEN WS-KEYWORD = 'PKGTO   '
                       MOVE FUNCTION NUMVAL(WS-KEYWORD-VAL)
                           TO WS-PARM-PKG-TO
                   WHEN WS-KEYWORD = 'SCANDEPS'
                       MOVE WS-KEYWORD-VAL(1:1) TO WS-PARM-SCAN-DEPS
                   WHEN WS-KEYWORD = 'DOTOUT  '
                       MOVE WS-KEYWORD-VAL(1:1) TO WS-PARM-DOT-OUT
                   WHEN WS-KEYWORD = 'JSONOUT '
                       MOVE WS-KEYWORD-VAL(1:1) TO WS-PARM-JSON-OUT
                   WHEN WS-KEYWORD = 'MAXDEPTH'
                       MOVE FUNCTION NUMVAL(WS-KEYWORD-VAL)
                           TO WS-PARM-MAX-DEPTH
                   WHEN WS-KEYWORD = 'STATUS  '
                       MOVE WS-KEYWORD-VAL(1:10) TO WS-PARM-FILTER-STS
                   WHEN OTHER
                       DISPLAY 'UNKNOWN PARM: ' WS-KEYWORD
               END-EVALUATE
           END-IF.

      *----------------------------------------------------------------*
       220-PARSE-CONN-LINE.
      *----------------------------------------------------------------*
           IF WS-CURR-LINE(1:1) = '*' OR
              WS-CURR-LINE = SPACES
               NEXT SENTENCE
           ELSE
               UNSTRING WS-CURR-LINE DELIMITED BY '='
                   INTO WS-KEYWORD WS-KEYWORD-VAL
               END-UNSTRING

               EVALUATE TRUE
                   WHEN WS-KEYWORD = 'LPAR    '
                       MOVE WS-KEYWORD-VAL(1:8) TO WS-CONN-LPAR
                   WHEN WS-KEYWORD = 'PORT    '
                       MOVE FUNCTION NUMVAL(WS-KEYWORD-VAL)
                           TO WS-CONN-PORT
                   WHEN WS-KEYWORD = 'USERID  '
                       MOVE WS-KEYWORD-VAL(1:8) TO WS-CONN-USERID
                   WHEN WS-KEYWORD = 'PASSWORD'
                       MOVE WS-KEYWORD-VAL(1:8) TO WS-CONN-PASSWD
               END-EVALUATE
           END-IF.

      *----------------------------------------------------------------*
       230-VALIDATE-PARMS.
      *----------------------------------------------------------------*
           IF WS-PARM-APPL = SPACES
               DISPLAY 'ERROR: APPL PARAMETER REQUIRED'
               MOVE 1001 TO WS-ABEND-CODE
               PERFORM 990-ABEND
           END-IF
           IF WS-CONN-LPAR = SPACES OR WS-CONN-PORT = ZEROES
               DISPLAY 'ERROR: LPAR AND PORT REQUIRED IN ZMFCONN'
               MOVE 1001 TO WS-ABEND-CODE
               PERFORM 990-ABEND
           END-IF
           DISPLAY '** PARMS OK - APPL=' WS-PARM-APPL
               ' SUBSYS=' WS-PARM-SUBSYS.

      *----------------------------------------------------------------*
       300-CONNECT-ZMF.
      *----------------------------------------------------------------*
           DISPLAY '** CONNECTING TO ZMF SERNET **'
           DISPLAY '   LPAR: ' WS-CONN-LPAR
           DISPLAY '   PORT: ' WS-CONN-PORT

           MOVE 'CONNECT ' TO SER-FUNCTION
           MOVE WS-CONN-LPAR    TO SER-HOST(1:8)
           MOVE WS-CONN-PORT    TO SER-PORT
           MOVE WS-CONN-USERID  TO SER-USERID
           MOVE WS-CONN-PASSWD  TO SER-PASSWORD
           MOVE WS-PARM-APPL    TO SER-APPL

           CALL 'SERXMLRQ' USING WS-SERNET-PLIST
           IF SER-RC NOT = ZEROES
               DISPLAY 'SERNET CONNECT FAILED RC=' SER-RC
               DISPLAY 'REASON: ' SER-REASON
               MOVE 1000 TO WS-ABEND-CODE
               PERFORM 990-ABEND
           END-IF

           MOVE SER-HANDLE TO WS-CONN-HANDLE
           MOVE 'Y' TO WS-CONN-ACTIVE
           DISPLAY '** CONNECTED TO ZMF. HANDLE=' WS-CONN-HANDLE.

      *----------------------------------------------------------------*
       400-SCAN-PACKAGES.
      *----------------------------------------------------------------*
           DISPLAY '** SCANNING ZMF PACKAGES **'

           PERFORM 410-BUILD-PKG-LIST-REQUEST
           PERFORM 420-INVOKE-SERNET
           PERFORM 430-PARSE-PKG-LIST-RESPONSE
           PERFORM 440-SCAN-EACH-PACKAGE.

      *----------------------------------------------------------------*
       410-BUILD-PKG-LIST-REQUEST.
      *----------------------------------------------------------------*
      *    BUILD SERNET XML FOR CMN8700I (PACKAGE LIST RETRIEVAL)      *
      *----------------------------------------------------------------*
           MOVE SPACES TO WS-XML-REQUEST
           STRING
               '<?xml version="1.0" encoding="IBM-1047"?>' X'25'
               '<CMnRequest>'                               X'25'
               '<service>8700</service>'                   X'25'
               '<userid>' DELIMITED SIZE
               WS-CONN-USERID DELIMITED SPACE
               '</userid>'                                  X'25'
               '<package>'                                  X'25'
               '<applName>' DELIMITED SIZE
               WS-PARM-APPL DELIMITED SPACE
               '</applName>'                                X'25'
               '<pkgStatus>'                               X'25'
               WS-PARM-FILTER-STS DELIMITED SPACE
               '</pkgStatus>'                              X'25'
               '</package>'                                X'25'
               '</CMnRequest>'
               INTO WS-XML-REQUEST
               DELIMITED SIZE
           END-STRING.

      *----------------------------------------------------------------*
       420-INVOKE-SERNET.
      *----------------------------------------------------------------*
           MOVE 'INVOKE  '   TO SER-FUNCTION
           MOVE WS-CONN-HANDLE TO SER-HANDLE
           SET SER-REQUEST-PTR TO ADDRESS OF WS-XML-REQUEST
           MOVE FUNCTION LENGTH(WS-XML-REQUEST)
               TO SER-REQUEST-LEN
           SET SER-RESPONSE-PTR TO ADDRESS OF WS-XML-RESPONSE
           MOVE FUNCTION LENGTH(WS-XML-RESPONSE)
               TO SER-RESPONSE-LEN

           CALL 'SERXMLRQ' USING WS-SERNET-PLIST
           IF SER-RC NOT = ZEROES
               DISPLAY 'SERNET INVOKE FAILED RC=' SER-RC
               DISPLAY 'REASON: ' SER-REASON
               MOVE 1002 TO WS-ABEND-CODE
               PERFORM 990-ABEND
           END-IF.

      *----------------------------------------------------------------*
       430-PARSE-PKG-LIST-RESPONSE.
      *----------------------------------------------------------------*
      *    PARSE XML RESPONSE AND POPULATE COMP TABLE                  *
      *    USES SIMPLIFIED POSITIONAL PARSE - PRODUCTION SHOULD USE    *
      *    XMLPARSE INTRINSIC OR HWTJXMLP                              *
      *----------------------------------------------------------------*
           MOVE 1 TO WS-PARSE-POS
           PERFORM 431-EXTRACT-PACKAGES
               UNTIL WS-PARSE-POS > FUNCTION LENGTH(WS-XML-RESPONSE)
                  OR WS-COMP-COUNT >= WS-COMP-MAX.

      *----------------------------------------------------------------*
       431-EXTRACT-PACKAGES.
      *----------------------------------------------------------------*
           CALL 'CMZXMLPK' USING
               WS-XML-RESPONSE
               WS-PARSE-POS
               WS-TEMP-PACKAGE
               WS-TEMP-STATUS
               WS-XML-RC
           IF WS-XML-RC = ZEROES
               PERFORM 435-ADD-PACKAGE-COMPONENTS
           ELSE
               MOVE 99999999 TO WS-PARSE-POS
           END-IF.

      *----------------------------------------------------------------*
       435-ADD-PACKAGE-COMPONENTS.
      *----------------------------------------------------------------*
      *    FOR EACH PACKAGE RETURNED, CALL CMN8500I TO GET COMPONENTS  *
      *----------------------------------------------------------------*
           MOVE WS-TEMP-PACKAGE TO SER-HANDLE
           PERFORM 436-BUILD-COMP-LIST-REQUEST
           PERFORM 420-INVOKE-SERNET
           PERFORM 437-PARSE-COMP-RESPONSE.

      *----------------------------------------------------------------*
       436-BUILD-COMP-LIST-REQUEST.
      *----------------------------------------------------------------*
      *    CMN8500I - COMPONENT LIST FOR A GIVEN PACKAGE               *
      *----------------------------------------------------------------*
           MOVE SPACES TO WS-XML-REQUEST
           STRING
               '<?xml version="1.0" encoding="IBM-1047"?>' X'25'
               '<CMnRequest>'                               X'25'
               '<service>8500</service>'                   X'25'
               '<package>'                                  X'25'
               '<packageId>' DELIMITED SIZE
               WS-TEMP-PACKAGE DELIMITED SPACE
               '</packageId>'                              X'25'
               '</package>'                                X'25'
               '</CMnRequest>'
               INTO WS-XML-REQUEST
               DELIMITED SIZE
           END-STRING.

      *----------------------------------------------------------------*
       437-PARSE-COMP-RESPONSE.
      *----------------------------------------------------------------*
      *    CALLS CMZXMLCP - XML COMPONENT PARSER SUBPROGRAM            *
      *    WHICH ITERATES THE XML AND CALLS BACK FOR EACH COMPONENT    *
      *----------------------------------------------------------------*
           CALL 'CMZXMLCP' USING
               WS-XML-RESPONSE
               WS-COMP-TABLE
               WS-COMP-COUNT
               WS-TEMP-PACKAGE
               WS-XML-RC
           IF WS-XML-RC NOT = ZEROES
               DISPLAY 'WARN: COMP PARSE RC=' WS-XML-RC
                   ' PKG=' WS-TEMP-PACKAGE
           END-IF
           IF WS-COMP-COUNT >= WS-COMP-MAX
               DISPLAY 'WARN: COMPONENT TABLE FULL AT ' WS-COMP-MAX
               MOVE 1003 TO WS-ABEND-CODE
               PERFORM 990-ABEND
           END-IF.

      *----------------------------------------------------------------*
       440-SCAN-EACH-PACKAGE.
      *----------------------------------------------------------------*
           DISPLAY '** TOTAL COMPONENTS FOUND: ' WS-COMP-COUNT

           IF WS-PARM-SCAN-DEPS = 'Y'
               PERFORM VARYING WS-COMP-IDX
                   FROM 1 BY 1
                   UNTIL WS-COMP-IDX > WS-COMP-COUNT
                   PERFORM 450-SCAN-COMPONENT-SOURCE
               END-PERFORM
           END-IF.

      *----------------------------------------------------------------*
       450-SCAN-COMPONENT-SOURCE.
      *----------------------------------------------------------------*
      *    RETRIEVE SOURCE AND EXTRACT CALL/COPY/EXEC DEPENDENCIES     *
      *----------------------------------------------------------------*
           MOVE WCE-NAME(WS-COMP-IDX)  TO WS-COMP-NAME-W
           MOVE WCE-TYPE(WS-COMP-IDX)  TO WS-COMP-TYPE-W

           EVALUATE WS-COMP-TYPE-W
               WHEN 'COB'
                   PERFORM 460-SCAN-COBOL-SOURCE
               WHEN 'CPY'
                   NEXT SENTENCE
               WHEN 'JCL'
                   PERFORM 470-SCAN-JCL-SOURCE
               WHEN 'PRC'
                   PERFORM 470-SCAN-JCL-SOURCE
               WHEN 'PLI'
                   PERFORM 480-SCAN-PLI-SOURCE
               WHEN 'ASM'
                   PERFORM 490-SCAN-ASM-SOURCE
               WHEN OTHER
                   NEXT SENTENCE
           END-EVALUATE.

      *----------------------------------------------------------------*
       460-SCAN-COBOL-SOURCE.
      *----------------------------------------------------------------*
      *    CALL CMN8600I TO GET SOURCE THEN SCAN FOR:                  *
      *      CALL 'PROGNAME'  -> CALL DEPENDENCY                       *
      *      COPY BOOKNAME    -> COPY DEPENDENCY                       *
      *      EXEC SQL         -> DB2 DEPENDENCY FLAG                   *
      *      EXEC CICS        -> CICS DEPENDENCY FLAG                  *
      *----------------------------------------------------------------*
           PERFORM 455-FETCH-COMPONENT-SOURCE

           MOVE 1 TO WS-PARSE-POS
           PERFORM UNTIL WS-PARSE-POS > FUNCTION LENGTH(WS-XML-RESPONSE)

               CALL 'CMZSRCCB' USING
                   WS-XML-RESPONSE
                   WS-PARSE-POS
                   WS-COMP-NAME-W
                   WS-DEP-TABLE
                   WS-XML-RC

               IF WS-XML-RC = 8
                   MOVE 99999999 TO WS-PARSE-POS
               END-IF
           END-PERFORM.

      *----------------------------------------------------------------*
       455-FETCH-COMPONENT-SOURCE.
      *----------------------------------------------------------------*
      *    CMN8600I - RETRIEVE SOURCE FOR NAMED COMPONENT              *
      *----------------------------------------------------------------*
           MOVE SPACES TO WS-XML-REQUEST
           STRING
               '<?xml version="1.0" encoding="IBM-1047"?>' X'25'
               '<CMnRequest>'                               X'25'
               '<service>8600</service>'                   X'25'
               '<component>'                               X'25'
               '<name>' DELIMITED SIZE
               WS-COMP-NAME-W DELIMITED SPACE
               '</name>'                                   X'25'
               '<type>' DELIMITED SIZE
               WS-COMP-TYPE-W DELIMITED SPACE
               '</type>'                                   X'25'
               '<package>' DELIMITED SIZE
               WCE-PACKAGE(WS-COMP-IDX) DELIMITED SPACE
               '</package>'                                X'25'
               '</component>'                              X'25'
               '</CMnRequest>'
               INTO WS-XML-REQUEST
               DELIMITED SIZE
           END-STRING
           PERFORM 420-INVOKE-SERNET
           PERFORM 456-EXTRACT-SOURCE.

      *----------------------------------------------------------------*
       456-EXTRACT-SOURCE.
      *----------------------------------------------------------------*
      *    REPACK 8600 XML PAYLOAD INTO 80-COL SOURCE RECORDS SO THE   *
      *    CMZSRC* SCANNERS CAN WALK WS-XML-RESPONSE AS FLAT SOURCE.   *
      *----------------------------------------------------------------*
           CALL 'CMZXMLSRC' USING
               WS-XML-RESPONSE
               WS-XML-RC
           IF WS-XML-RC = 4
               DISPLAY 'WARN: NO <source> IN 8600 RESPONSE FOR '
                   WS-COMP-NAME-W
           END-IF
           IF WS-XML-RC = 8
               DISPLAY 'WARN: MALFORMED 8600 PAYLOAD FOR '
                   WS-COMP-NAME-W
           END-IF.

      *----------------------------------------------------------------*
       470-SCAN-JCL-SOURCE.
      *----------------------------------------------------------------*
      *    SCAN JCL FOR:                                               *
      *      //stepname EXEC PGM=xxx -> PROGRAM DEPENDENCY             *
      *      //stepname EXEC PROC=xxx -> PROC DEPENDENCY               *
      *      // JCLLIB ORDER=(xxx) -> PROC LIBRARY                     *
      *----------------------------------------------------------------*
           PERFORM 455-FETCH-COMPONENT-SOURCE

           CALL 'CMZSRCJC' USING
               WS-XML-RESPONSE
               WS-COMP-NAME-W
               WS-COMP-TYPE-W
               WS-DEP-TABLE
               WS-XML-RC.

      *----------------------------------------------------------------*
       480-SCAN-PLI-SOURCE.
      *----------------------------------------------------------------*
           PERFORM 455-FETCH-COMPONENT-SOURCE

           CALL 'CMZSRCPL' USING
               WS-XML-RESPONSE
               WS-COMP-NAME-W
               WS-DEP-TABLE
               WS-XML-RC.

      *----------------------------------------------------------------*
       490-SCAN-ASM-SOURCE.
      *----------------------------------------------------------------*
           PERFORM 455-FETCH-COMPONENT-SOURCE

           CALL 'CMZSRCAS' USING
               WS-XML-RESPONSE
               WS-COMP-NAME-W
               WS-DEP-TABLE
               WS-XML-RC.

      *----------------------------------------------------------------*
       500-BUILD-DEPENDENCY-GRAPH.
      *----------------------------------------------------------------*
           DISPLAY '** BUILDING DEPENDENCY GRAPH **'
           DISPLAY '   DEPENDENCIES FOUND: ' WS-DEP-COUNT.

      *----------------------------------------------------------------*
       600-CATEGORISE-COMPONENTS.
      *----------------------------------------------------------------*
           DISPLAY '** CATEGORISING COMPONENTS FOR GITHUB MIGRATION **'

           PERFORM VARYING WS-COMP-IDX
               FROM 1 BY 1
               UNTIL WS-COMP-IDX > WS-COMP-COUNT

               PERFORM 610-ASSIGN-CATEGORY
               PERFORM 620-INCREMENT-COUNTERS
           END-PERFORM

           ADD WS-CNT-COBOL  TO WS-CNT-TOTAL
           ADD WS-CNT-COPY   TO WS-CNT-TOTAL
           ADD WS-CNT-JCL    TO WS-CNT-TOTAL
           ADD WS-CNT-PROC   TO WS-CNT-TOTAL
           ADD WS-CNT-PLI    TO WS-CNT-TOTAL
           ADD WS-CNT-ASM    TO WS-CNT-TOTAL
           ADD WS-CNT-REXX   TO WS-CNT-TOTAL
           ADD WS-CNT-CLIST  TO WS-CNT-TOTAL
           ADD WS-CNT-OTHER  TO WS-CNT-TOTAL.

      *----------------------------------------------------------------*
       610-ASSIGN-CATEGORY.
      *----------------------------------------------------------------*
           EVALUATE WCE-TYPE(WS-COMP-IDX)
               WHEN 'COB'
                   MOVE 'COBOL PROGRAM       ' TO WCE-CATEGORY(WS-COMP-IDX)
                   MOVE WGM-GITHUB-DIR(1)      TO WCE-GITHUB-DIR(WS-COMP-IDX)
               WHEN 'CPY'
                   MOVE 'COPYBOOK            ' TO WCE-CATEGORY(WS-COMP-IDX)
                   MOVE WGM-GITHUB-DIR(2)      TO WCE-GITHUB-DIR(WS-COMP-IDX)
               WHEN 'JCL'
                   MOVE 'JCL JOB             ' TO WCE-CATEGORY(WS-COMP-IDX)
                   MOVE WGM-GITHUB-DIR(3)      TO WCE-GITHUB-DIR(WS-COMP-IDX)
               WHEN 'PRC'
                   MOVE 'JCL PROC            ' TO WCE-CATEGORY(WS-COMP-IDX)
                   MOVE WGM-GITHUB-DIR(4)      TO WCE-GITHUB-DIR(WS-COMP-IDX)
               WHEN 'PLI'
                   MOVE 'PL/I PROGRAM        ' TO WCE-CATEGORY(WS-COMP-IDX)
                   MOVE WGM-GITHUB-DIR(5)      TO WCE-GITHUB-DIR(WS-COMP-IDX)
               WHEN 'ASM'
                   MOVE 'ASSEMBLER           ' TO WCE-CATEGORY(WS-COMP-IDX)
                   MOVE WGM-GITHUB-DIR(6)      TO WCE-GITHUB-DIR(WS-COMP-IDX)
               WHEN 'REX'
                   MOVE 'REXX SCRIPT         ' TO WCE-CATEGORY(WS-COMP-IDX)
                   MOVE WGM-GITHUB-DIR(7)      TO WCE-GITHUB-DIR(WS-COMP-IDX)
               WHEN 'CLT'
                   MOVE 'CLIST               ' TO WCE-CATEGORY(WS-COMP-IDX)
                   MOVE WGM-GITHUB-DIR(8)      TO WCE-GITHUB-DIR(WS-COMP-IDX)
               WHEN OTHER
                   MOVE 'OTHER/BINARY        ' TO WCE-CATEGORY(WS-COMP-IDX)
                   MOVE WGM-GITHUB-DIR(9)      TO WCE-GITHUB-DIR(WS-COMP-IDX)
           END-EVALUATE.

      *----------------------------------------------------------------*
       620-INCREMENT-COUNTERS.
      *----------------------------------------------------------------*
           EVALUATE WCE-TYPE(WS-COMP-IDX)
               WHEN 'COB' ADD 1 TO WS-CNT-COBOL
               WHEN 'CPY' ADD 1 TO WS-CNT-COPY
               WHEN 'JCL' ADD 1 TO WS-CNT-JCL
               WHEN 'PRC' ADD 1 TO WS-CNT-PROC
               WHEN 'PLI' ADD 1 TO WS-CNT-PLI
               WHEN 'ASM' ADD 1 TO WS-CNT-ASM
               WHEN 'REX' ADD 1 TO WS-CNT-REXX
               WHEN 'CLT' ADD 1 TO WS-CNT-CLIST
               WHEN OTHER ADD 1 TO WS-CNT-OTHER
           END-EVALUATE.

      *================================================================*
      * 700 - CATEGORISATION REPORT                                    *
      *================================================================*
       700-WRITE-REPORTS.
      *----------------------------------------------------------------*
           DISPLAY '** WRITING CATEGORISATION REPORT **'
           PERFORM 710-RPT-HEADER
           PERFORM 720-RPT-SUMMARY
           PERFORM 730-RPT-COMPONENT-DETAIL
           PERFORM 740-RPT-GITHUB-STRUCTURE.

      *----------------------------------------------------------------*
       710-RPT-HEADER.
      *----------------------------------------------------------------*
           MOVE SPACES TO WS-RPT-LINE
           STRING
               '1CMZSCNR - CHANGEMAN ZMF CODEBASE SCANNER       '
               'DATE: ' WS-DATE '  TIME: ' WS-TIME
               INTO WS-RPT-LINE DELIMITED SIZE
           WRITE RPTCAT-REC FROM WS-RPT-LINE

           MOVE SPACES TO WS-RPT-LINE
           STRING
               ' APPLICATION: ' WS-PARM-APPL
               '  SUBSYSTEM: '  WS-PARM-SUBSYS
               '  GITHUB MIGRATION CATEGORISATION REPORT'
               INTO WS-RPT-LINE DELIMITED SIZE
           WRITE RPTCAT-REC FROM WS-RPT-LINE

           MOVE ALL '-' TO WS-RPT-LINE
           WRITE RPTCAT-REC FROM WS-RPT-LINE.

      *----------------------------------------------------------------*
       720-RPT-SUMMARY.
      *----------------------------------------------------------------*
           MOVE SPACES TO WS-RPT-LINE
           MOVE ' COMPONENT CATEGORY SUMMARY' TO WS-RPT-LINE
           WRITE RPTCAT-REC FROM WS-RPT-LINE

           MOVE ALL '-' TO WS-RPT-LINE(1:60)
           WRITE RPTCAT-REC FROM WS-RPT-LINE

           PERFORM 721-WRITE-SUMMARY-LINE VARYING WS-COMP-IDX
               FROM 1 BY 1 UNTIL WS-COMP-IDX > 9

           MOVE SPACES TO WS-RPT-LINE
           STRING ' TOTAL COMPONENTS : ' WS-CNT-TOTAL
                  '  TOTAL DEPENDENCIES : ' WS-DEP-COUNT
               INTO WS-RPT-LINE DELIMITED SIZE
           WRITE RPTCAT-REC FROM WS-RPT-LINE.

      *----------------------------------------------------------------*
       721-WRITE-SUMMARY-LINE.
      *----------------------------------------------------------------*
           EVALUATE WS-COMP-IDX
               WHEN 1
                   MOVE SPACES TO WS-RPT-LINE
                   STRING ' COBOL PROGRAMS   : ' WS-CNT-COBOL
                       '  GITHUB PATH: ' WGM-GITHUB-DIR(1)
                       INTO WS-RPT-LINE DELIMITED SIZE
                   WRITE RPTCAT-REC FROM WS-RPT-LINE
               WHEN 2
                   MOVE SPACES TO WS-RPT-LINE
                   STRING ' COPYBOOKS        : ' WS-CNT-COPY
                       '  GITHUB PATH: ' WGM-GITHUB-DIR(2)
                       INTO WS-RPT-LINE DELIMITED SIZE
                   WRITE RPTCAT-REC FROM WS-RPT-LINE
               WHEN 3
                   MOVE SPACES TO WS-RPT-LINE
                   STRING ' JCL JOBS         : ' WS-CNT-JCL
                       '  GITHUB PATH: ' WGM-GITHUB-DIR(3)
                       INTO WS-RPT-LINE DELIMITED SIZE
                   WRITE RPTCAT-REC FROM WS-RPT-LINE
               WHEN 4
                   MOVE SPACES TO WS-RPT-LINE
                   STRING ' JCL PROCS        : ' WS-CNT-PROC
                       '  GITHUB PATH: ' WGM-GITHUB-DIR(4)
                       INTO WS-RPT-LINE DELIMITED SIZE
                   WRITE RPTCAT-REC FROM WS-RPT-LINE
               WHEN 5
                   MOVE SPACES TO WS-RPT-LINE
                   STRING ' PL/I PROGRAMS    : ' WS-CNT-PLI
                       '  GITHUB PATH: ' WGM-GITHUB-DIR(5)
                       INTO WS-RPT-LINE DELIMITED SIZE
                   WRITE RPTCAT-REC FROM WS-RPT-LINE
               WHEN 6
                   MOVE SPACES TO WS-RPT-LINE
                   STRING ' ASSEMBLER        : ' WS-CNT-ASM
                       '  GITHUB PATH: ' WGM-GITHUB-DIR(6)
                       INTO WS-RPT-LINE DELIMITED SIZE
                   WRITE RPTCAT-REC FROM WS-RPT-LINE
               WHEN 7
                   MOVE SPACES TO WS-RPT-LINE
                   STRING ' REXX SCRIPTS     : ' WS-CNT-REXX
                       '  GITHUB PATH: ' WGM-GITHUB-DIR(7)
                       INTO WS-RPT-LINE DELIMITED SIZE
                   WRITE RPTCAT-REC FROM WS-RPT-LINE
               WHEN 8
                   MOVE SPACES TO WS-RPT-LINE
                   STRING ' CLIST            : ' WS-CNT-CLIST
                       '  GITHUB PATH: ' WGM-GITHUB-DIR(8)
                       INTO WS-RPT-LINE DELIMITED SIZE
                   WRITE RPTCAT-REC FROM WS-RPT-LINE
               WHEN 9
                   MOVE SPACES TO WS-RPT-LINE
                   STRING ' OTHER/BINARY     : ' WS-CNT-OTHER
                       '  GITHUB PATH: ' WGM-GITHUB-DIR(9)
                       INTO WS-RPT-LINE DELIMITED SIZE
                   WRITE RPTCAT-REC FROM WS-RPT-LINE
           END-EVALUATE.

      *----------------------------------------------------------------*
       730-RPT-COMPONENT-DETAIL.
      *----------------------------------------------------------------*
           MOVE SPACES TO WS-RPT-LINE
           MOVE ' COMPONENT DETAIL LISTING' TO WS-RPT-LINE
           WRITE RPTCAT-REC FROM WS-RPT-LINE

           MOVE SPACES TO WS-RPT-LINE
           STRING
               ' COMP-NAME TYPE CATEGORY             PKG        '
               ' STATUS     GITHUB-PATH'
               INTO WS-RPT-LINE DELIMITED SIZE
           WRITE RPTCAT-REC FROM WS-RPT-LINE

           PERFORM VARYING WS-COMP-IDX
               FROM 1 BY 1
               UNTIL WS-COMP-IDX > WS-COMP-COUNT
               MOVE SPACES TO WS-RPT-LINE
               STRING
                   ' ' WCE-NAME(WS-COMP-IDX)
                   ' '  WCE-TYPE(WS-COMP-IDX)
                   ' '  WCE-CATEGORY(WS-COMP-IDX)
                   ' '  WCE-PACKAGE(WS-COMP-IDX)
                   ' '  WCE-STATUS(WS-COMP-IDX)
                   ' '  WCE-GITHUB-DIR(WS-COMP-IDX)
                   INTO WS-RPT-LINE DELIMITED SIZE
               WRITE RPTCAT-REC FROM WS-RPT-LINE
           END-PERFORM.

      *----------------------------------------------------------------*
       740-RPT-GITHUB-STRUCTURE.
      *----------------------------------------------------------------*
           MOVE SPACES TO WS-RPT-LINE
           MOVE ' PROPOSED GITHUB REPOSITORY STRUCTURE' TO WS-RPT-LINE
           WRITE RPTCAT-REC FROM WS-RPT-LINE

           MOVE SPACES TO WS-RPT-LINE
           MOVE ' .' TO WS-RPT-LINE
           WRITE RPTCAT-REC FROM WS-RPT-LINE

           MOVE ' |-- src/'                        TO WS-RPT-LINE
           WRITE RPTCAT-REC FROM WS-RPT-LINE
           MOVE ' |   |-- cobol/'                  TO WS-RPT-LINE
           WRITE RPTCAT-REC FROM WS-RPT-LINE
           MOVE ' |   |   |-- programs/    (*.cbl)'  TO WS-RPT-LINE
           WRITE RPTCAT-REC FROM WS-RPT-LINE
           MOVE ' |   |   |-- copybooks/   (*.cpy)'  TO WS-RPT-LINE
           WRITE RPTCAT-REC FROM WS-RPT-LINE
           MOVE ' |   |-- pli/programs/    (*.pli)'  TO WS-RPT-LINE
           WRITE RPTCAT-REC FROM WS-RPT-LINE
           MOVE ' |   |-- assembler/       (*.asm)'  TO WS-RPT-LINE
           WRITE RPTCAT-REC FROM WS-RPT-LINE
           MOVE ' |   |-- rexx/            (*.rexx)' TO WS-RPT-LINE
           WRITE RPTCAT-REC FROM WS-RPT-LINE
           MOVE ' |   |-- clist/           (*.clist)'TO WS-RPT-LINE
           WRITE RPTCAT-REC FROM WS-RPT-LINE
           MOVE ' |-- jcl/'                         TO WS-RPT-LINE
           WRITE RPTCAT-REC FROM WS-RPT-LINE
           MOVE ' |   |-- jobs/            (*.jcl)'  TO WS-RPT-LINE
           WRITE RPTCAT-REC FROM WS-RPT-LINE
           MOVE ' |   |-- procs/           (*.proc)' TO WS-RPT-LINE
           WRITE RPTCAT-REC FROM WS-RPT-LINE
           MOVE ' |-- other/'                       TO WS-RPT-LINE
           WRITE RPTCAT-REC FROM WS-RPT-LINE
           MOVE ' |-- docs/'                        TO WS-RPT-LINE
           WRITE RPTCAT-REC FROM WS-RPT-LINE
           MOVE ' |-- .github/workflows/   (cicd)'   TO WS-RPT-LINE
           WRITE RPTCAT-REC FROM WS-RPT-LINE
           MOVE ' |-- dependency-graph.dot'          TO WS-RPT-LINE
           WRITE RPTCAT-REC FROM WS-RPT-LINE
           MOVE ' |-- components.json'               TO WS-RPT-LINE
           WRITE RPTCAT-REC FROM WS-RPT-LINE.

      *================================================================*
      * 800 - GRAPHVIZ DOT DEPENDENCY GRAPH OUTPUT                     *
      *================================================================*
       800-WRITE-DOT-GRAPH.
      *----------------------------------------------------------------*
           DISPLAY '** WRITING GRAPHVIZ DOT FILE **'

           MOVE SPACES TO WS-DOT-LINE
           MOVE 'digraph ZMF_Codebase {' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE

           MOVE SPACES TO WS-DOT-LINE
           MOVE '  graph [' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE SPACES TO WS-DOT-LINE
           MOVE '    label="ChangeMan ZMF Codebase Dependency Graph"'
               TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE SPACES TO WS-DOT-LINE
           MOVE '    rankdir=LR' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE SPACES TO WS-DOT-LINE
           MOVE '    splines=ortho' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE SPACES TO WS-DOT-LINE
           MOVE '    nodesep=0.5' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE SPACES TO WS-DOT-LINE
           MOVE '    compound=true' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE SPACES TO WS-DOT-LINE
           MOVE '  ];' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE

           PERFORM 810-DOT-NODE-STYLES
           PERFORM 820-DOT-SUBGRAPH-BY-TYPE
           PERFORM 830-DOT-EDGES
           PERFORM 840-DOT-LEGEND

           MOVE '}' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE.

      *----------------------------------------------------------------*
       810-DOT-NODE-STYLES.
      *----------------------------------------------------------------*
      *    DEFINE NODE SHAPES AND COLORS PER COMPONENT TYPE            *
      *----------------------------------------------------------------*
           MOVE SPACES TO WS-DOT-LINE
           MOVE '  /* NODE STYLE DEFINITIONS */' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE

           MOVE SPACES TO WS-DOT-LINE
           STRING
               '  node_COB [shape=box, style=filled,'
               ' fillcolor="#4A90D9", fontcolor=white,'
               ' fontname="Courier"];'
               INTO WS-DOT-LINE DELIMITED SIZE
           WRITE DOTFILE-REC FROM WS-DOT-LINE

           MOVE SPACES TO WS-DOT-LINE
           STRING
               '  node_CPY [shape=note, style=filled,'
               ' fillcolor="#7ED321", fontcolor=white,'
               ' fontname="Courier"];'
               INTO WS-DOT-LINE DELIMITED SIZE
           WRITE DOTFILE-REC FROM WS-DOT-LINE

           MOVE SPACES TO WS-DOT-LINE
           STRING
               '  node_JCL [shape=parallelogram, style=filled,'
               ' fillcolor="#F5A623", fontcolor=white,'
               ' fontname="Courier"];'
               INTO WS-DOT-LINE DELIMITED SIZE
           WRITE DOTFILE-REC FROM WS-DOT-LINE

           MOVE SPACES TO WS-DOT-LINE
           STRING
               '  node_PRC [shape=hexagon, style=filled,'
               ' fillcolor="#BD10E0", fontcolor=white,'
               ' fontname="Courier"];'
               INTO WS-DOT-LINE DELIMITED SIZE
           WRITE DOTFILE-REC FROM WS-DOT-LINE

           MOVE SPACES TO WS-DOT-LINE
           STRING
               '  node_PLI [shape=diamond, style=filled,'
               ' fillcolor="#D0021B", fontcolor=white,'
               ' fontname="Courier"];'
               INTO WS-DOT-LINE DELIMITED SIZE
           WRITE DOTFILE-REC FROM WS-DOT-LINE

           MOVE SPACES TO WS-DOT-LINE
           STRING
               '  node_ASM [shape=octagon, style=filled,'
               ' fillcolor="#9B9B9B", fontcolor=white,'
               ' fontname="Courier"];'
               INTO WS-DOT-LINE DELIMITED SIZE
           WRITE DOTFILE-REC FROM WS-DOT-LINE.

      *----------------------------------------------------------------*
       820-DOT-SUBGRAPH-BY-TYPE.
      *----------------------------------------------------------------*
      *    GROUP NODES INTO SUBGRAPHS (CLUSTERS) BY TYPE               *
      *    ONE CLUSTER PER TYPE FOR GRAPHIFY-STYLE LAYOUT              *
      *----------------------------------------------------------------*
           PERFORM 821-DOT-SUBGRAPH-COB
           PERFORM 822-DOT-SUBGRAPH-CPY
           PERFORM 823-DOT-SUBGRAPH-JCL
           PERFORM 824-DOT-SUBGRAPH-PRC
           PERFORM 825-DOT-SUBGRAPH-PLI
           PERFORM 826-DOT-SUBGRAPH-OTHER.

      *----------------------------------------------------------------*
       821-DOT-SUBGRAPH-COB.
      *----------------------------------------------------------------*
           MOVE '  subgraph cluster_COBOL {' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE '    label="COBOL Programs";' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE '    style=filled; fillcolor="#EAF4FB";' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE

           PERFORM VARYING WS-COMP-IDX
               FROM 1 BY 1
               UNTIL WS-COMP-IDX > WS-COMP-COUNT
               IF WCE-TYPE(WS-COMP-IDX) = 'COB'
                   MOVE SPACES TO WS-DOT-LINE
                   STRING
                       '    "' WCE-NAME(WS-COMP-IDX)
                       '" [shape=box, style=filled,'
                       ' fillcolor="#4A90D9", fontcolor=white,'
                       ' tooltip="PKG:' WCE-PACKAGE(WS-COMP-IDX)
                       ' STS:' WCE-STATUS(WS-COMP-IDX)
                       '"];'
                       INTO WS-DOT-LINE DELIMITED SIZE
                   WRITE DOTFILE-REC FROM WS-DOT-LINE
               END-IF
           END-PERFORM

           MOVE '  }' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE.

      *----------------------------------------------------------------*
       822-DOT-SUBGRAPH-CPY.
      *----------------------------------------------------------------*
           MOVE '  subgraph cluster_COPY {' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE '    label="Copybooks";' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE '    style=filled; fillcolor="#F0FBF0";' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE

           PERFORM VARYING WS-COMP-IDX
               FROM 1 BY 1
               UNTIL WS-COMP-IDX > WS-COMP-COUNT
               IF WCE-TYPE(WS-COMP-IDX) = 'CPY'
                   MOVE SPACES TO WS-DOT-LINE
                   STRING
                       '    "' WCE-NAME(WS-COMP-IDX)
                       '" [shape=note, style=filled,'
                       ' fillcolor="#7ED321", fontcolor=white];'
                       INTO WS-DOT-LINE DELIMITED SIZE
                   WRITE DOTFILE-REC FROM WS-DOT-LINE
               END-IF
           END-PERFORM

           MOVE '  }' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE.

      *----------------------------------------------------------------*
       823-DOT-SUBGRAPH-JCL.
      *----------------------------------------------------------------*
           MOVE '  subgraph cluster_JCL {' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE '    label="JCL Jobs";' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE '    style=filled; fillcolor="#FFF8EC";' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE

           PERFORM VARYING WS-COMP-IDX
               FROM 1 BY 1
               UNTIL WS-COMP-IDX > WS-COMP-COUNT
               IF WCE-TYPE(WS-COMP-IDX) = 'JCL'
                   MOVE SPACES TO WS-DOT-LINE
                   STRING
                       '    "' WCE-NAME(WS-COMP-IDX)
                       '" [shape=parallelogram, style=filled,'
                       ' fillcolor="#F5A623", fontcolor=white];'
                       INTO WS-DOT-LINE DELIMITED SIZE
                   WRITE DOTFILE-REC FROM WS-DOT-LINE
               END-IF
           END-PERFORM

           MOVE '  }' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE.

      *----------------------------------------------------------------*
       824-DOT-SUBGRAPH-PRC.
      *----------------------------------------------------------------*
           MOVE '  subgraph cluster_PROC {' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE '    label="JCL Procs";' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE '    style=filled; fillcolor="#F9EEF9";' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE

           PERFORM VARYING WS-COMP-IDX
               FROM 1 BY 1
               UNTIL WS-COMP-IDX > WS-COMP-COUNT
               IF WCE-TYPE(WS-COMP-IDX) = 'PRC'
                   MOVE SPACES TO WS-DOT-LINE
                   STRING
                       '    "' WCE-NAME(WS-COMP-IDX)
                       '" [shape=hexagon, style=filled,'
                       ' fillcolor="#BD10E0", fontcolor=white];'
                       INTO WS-DOT-LINE DELIMITED SIZE
                   WRITE DOTFILE-REC FROM WS-DOT-LINE
               END-IF
           END-PERFORM

           MOVE '  }' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE.

      *----------------------------------------------------------------*
       825-DOT-SUBGRAPH-PLI.
      *----------------------------------------------------------------*
           MOVE '  subgraph cluster_PLI {' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE '    label="PL/I Programs";' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE '    style=filled; fillcolor="#FDEAEA";' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE

           PERFORM VARYING WS-COMP-IDX
               FROM 1 BY 1
               UNTIL WS-COMP-IDX > WS-COMP-COUNT
               IF WCE-TYPE(WS-COMP-IDX) = 'PLI'
                   MOVE SPACES TO WS-DOT-LINE
                   STRING
                       '    "' WCE-NAME(WS-COMP-IDX)
                       '" [shape=diamond, style=filled,'
                       ' fillcolor="#D0021B", fontcolor=white];'
                       INTO WS-DOT-LINE DELIMITED SIZE
                   WRITE DOTFILE-REC FROM WS-DOT-LINE
               END-IF
           END-PERFORM

           MOVE '  }' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE.

      *----------------------------------------------------------------*
       826-DOT-SUBGRAPH-OTHER.
      *----------------------------------------------------------------*
           MOVE '  subgraph cluster_OTHER {' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE '    label="ASM/REXX/CLIST/Other";' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE '    style=filled; fillcolor="#F5F5F5";' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE

           PERFORM VARYING WS-COMP-IDX
               FROM 1 BY 1
               UNTIL WS-COMP-IDX > WS-COMP-COUNT
               IF WCE-TYPE(WS-COMP-IDX) = 'ASM' OR 'REX' OR
                  WCE-TYPE(WS-COMP-IDX) = 'CLT' OR 'OTH'
                   MOVE SPACES TO WS-DOT-LINE
                   STRING
                       '    "' WCE-NAME(WS-COMP-IDX)
                       '" [shape=ellipse, style=filled,'
                       ' fillcolor="#9B9B9B", fontcolor=white];'
                       INTO WS-DOT-LINE DELIMITED SIZE
                   WRITE DOTFILE-REC FROM WS-DOT-LINE
               END-IF
           END-PERFORM

           MOVE '  }' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE.

      *----------------------------------------------------------------*
       830-DOT-EDGES.
      *----------------------------------------------------------------*
      *    WRITE DIRECTED EDGES FOR EACH DEPENDENCY                    *
      *    COLOR-CODED BY DEPENDENCY TYPE                              *
      *----------------------------------------------------------------*
           MOVE SPACES TO WS-DOT-LINE
           MOVE '  /* DEPENDENCY EDGES */' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE

           PERFORM VARYING WS-DEP-IDX
               FROM 1 BY 1
               UNTIL WS-DEP-IDX > WS-DEP-COUNT

               MOVE SPACES TO WS-DOT-LINE

               EVALUATE TRUE
                   WHEN WDE-IS-CALL(WS-DEP-IDX)
                       STRING
                           '  "' WDE-FROM-NAME(WS-DEP-IDX)
                           '" -> "'
                           WDE-TO-NAME(WS-DEP-IDX)
                           '" [color="#4A90D9", label="CALL",'
                           ' penwidth=2];'
                           INTO WS-DOT-LINE DELIMITED SIZE

                   WHEN WDE-IS-COPY(WS-DEP-IDX)
                       STRING
                           '  "' WDE-FROM-NAME(WS-DEP-IDX)
                           '" -> "'
                           WDE-TO-NAME(WS-DEP-IDX)
                           '" [color="#7ED321", label="COPY",'
                           ' style=dashed];'
                           INTO WS-DOT-LINE DELIMITED SIZE

                   WHEN WDE-IS-EXEC(WS-DEP-IDX)
                       STRING
                           '  "' WDE-FROM-NAME(WS-DEP-IDX)
                           '" -> "'
                           WDE-TO-NAME(WS-DEP-IDX)
                           '" [color="#F5A623", label="EXEC",'
                           ' penwidth=2];'
                           INTO WS-DOT-LINE DELIMITED SIZE

                   WHEN OTHER
                       STRING
                           '  "' WDE-FROM-NAME(WS-DEP-IDX)
                           '" -> "'
                           WDE-TO-NAME(WS-DEP-IDX)
                           '" [color="#9B9B9B"];'
                           INTO WS-DOT-LINE DELIMITED SIZE
               END-EVALUATE

               WRITE DOTFILE-REC FROM WS-DOT-LINE
           END-PERFORM.

      *----------------------------------------------------------------*
       840-DOT-LEGEND.
      *----------------------------------------------------------------*
           MOVE SPACES TO WS-DOT-LINE
           MOVE '  subgraph cluster_legend {' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE '    label="Legend"; style=solid;' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE '    L_COB [label="COBOL",   shape=box,'
               TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE '      style=filled, fillcolor="#4A90D9",'
               TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE '      fontcolor=white];' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE '    L_CPY [label="COPYBOOK",shape=note,'
               TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE '      style=filled, fillcolor="#7ED321",'
               TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE '      fontcolor=white];' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE '    L_JCL [label="JCL JOB", shape=parallelogram,'
               TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE '      style=filled, fillcolor="#F5A623",'
               TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE '      fontcolor=white];' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE '    L_PRC [label="PROC",    shape=hexagon,'
               TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE '      style=filled, fillcolor="#BD10E0",'
               TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE '      fontcolor=white];' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE
           MOVE '  }' TO WS-DOT-LINE
           WRITE DOTFILE-REC FROM WS-DOT-LINE.

      *================================================================*
      * 900 - JSON MANIFEST (GITHUB MIGRATION MANIFEST)                *
      *================================================================*
       900-WRITE-JSON-MANIFEST.
      *----------------------------------------------------------------*
           DISPLAY '** WRITING JSON MIGRATION MANIFEST **'
           PERFORM 901-JSON-HEADER
           PERFORM 902-JSON-GH-STRUCT
           PERFORM 903-JSON-SUMMARY
           PERFORM 904-JSON-COMPONENTS
           PERFORM 906-JSON-DEPENDENCIES
           PERFORM 908-JSON-CLOSE.

      *----------------------------------------------------------------*
       901-JSON-HEADER.
      *----------------------------------------------------------------*
           MOVE SPACES TO WS-JSON-LINE
           MOVE 1 TO WS-JSON-PTR
           STRING
               '{"application":"'   DELIMITED SIZE
               WS-PARM-APPL         DELIMITED SPACE
               '","subsystem":"'    DELIMITED SIZE
               WS-PARM-SUBSYS       DELIMITED SPACE
               '","scan_date":"'    DELIMITED SIZE
               WS-DATE              DELIMITED SIZE
               '","scanner_version":"1.0.0"'
                                    DELIMITED SIZE
               INTO WS-JSON-LINE
               WITH POINTER WS-JSON-PTR
           END-STRING

           MOVE WS-CNT-TOTAL TO WS-NUM-EDIT
           STRING
               ',"total_components":'                DELIMITED SIZE
               FUNCTION TRIM(WS-NUM-EDIT LEADING)    DELIMITED SIZE
               INTO WS-JSON-LINE
               WITH POINTER WS-JSON-PTR
           END-STRING

           MOVE WS-DEP-COUNT TO WS-NUM-EDIT
           STRING
               ',"total_dependencies":'              DELIMITED SIZE
               FUNCTION TRIM(WS-NUM-EDIT LEADING)    DELIMITED SIZE
               INTO WS-JSON-LINE
               WITH POINTER WS-JSON-PTR
           END-STRING
           WRITE JSONOUT-REC FROM WS-JSON-LINE.

      *----------------------------------------------------------------*
       902-JSON-GH-STRUCT.
      *----------------------------------------------------------------*
           MOVE SPACES TO WS-JSON-LINE
           STRING
               ',"github_structure":{'                DELIMITED SIZE
               '"cobol_programs":"src/cobol/programs"' DELIMITED SIZE
               ',"copybooks":"src/cobol/copybooks"'   DELIMITED SIZE
               ',"jcl_jobs":"jcl/jobs"'               DELIMITED SIZE
               ',"jcl_procs":"jcl/procs"'             DELIMITED SIZE
               ',"pli_programs":"src/pli/programs"'   DELIMITED SIZE
               ',"assembler":"src/assembler"'         DELIMITED SIZE
               ',"rexx":"src/rexx"'                   DELIMITED SIZE
               ',"clist":"src/clist"'                 DELIMITED SIZE
               ',"other":"other"}'                    DELIMITED SIZE
               INTO WS-JSON-LINE
           END-STRING
           WRITE JSONOUT-REC FROM WS-JSON-LINE.

      *----------------------------------------------------------------*
       903-JSON-SUMMARY.
      *----------------------------------------------------------------*
           MOVE SPACES TO WS-JSON-LINE
           MOVE 1 TO WS-JSON-PTR
           STRING ',"summary":{' DELIMITED SIZE
               INTO WS-JSON-LINE WITH POINTER WS-JSON-PTR
           END-STRING

           MOVE 'COBOL_PROGRAMS  ' TO WS-CNT-EMIT-KEY
           MOVE WS-CNT-COBOL       TO WS-CNT-EMIT-VAL
           MOVE 'Y'                TO WS-CNT-EMIT-FIRST
           PERFORM 9031-EMIT-COUNT

           MOVE 'COPYBOOKS       ' TO WS-CNT-EMIT-KEY
           MOVE WS-CNT-COPY        TO WS-CNT-EMIT-VAL
           MOVE 'N'                TO WS-CNT-EMIT-FIRST
           PERFORM 9031-EMIT-COUNT

           MOVE 'JCL_JOBS        ' TO WS-CNT-EMIT-KEY
           MOVE WS-CNT-JCL         TO WS-CNT-EMIT-VAL
           PERFORM 9031-EMIT-COUNT

           MOVE 'JCL_PROCS       ' TO WS-CNT-EMIT-KEY
           MOVE WS-CNT-PROC        TO WS-CNT-EMIT-VAL
           PERFORM 9031-EMIT-COUNT

           MOVE 'PLI_PROGRAMS    ' TO WS-CNT-EMIT-KEY
           MOVE WS-CNT-PLI         TO WS-CNT-EMIT-VAL
           PERFORM 9031-EMIT-COUNT

           MOVE 'ASSEMBLER       ' TO WS-CNT-EMIT-KEY
           MOVE WS-CNT-ASM         TO WS-CNT-EMIT-VAL
           PERFORM 9031-EMIT-COUNT

           MOVE 'REXX            ' TO WS-CNT-EMIT-KEY
           MOVE WS-CNT-REXX        TO WS-CNT-EMIT-VAL
           PERFORM 9031-EMIT-COUNT

           MOVE 'CLIST           ' TO WS-CNT-EMIT-KEY
           MOVE WS-CNT-CLIST       TO WS-CNT-EMIT-VAL
           PERFORM 9031-EMIT-COUNT

           MOVE 'OTHER           ' TO WS-CNT-EMIT-KEY
           MOVE WS-CNT-OTHER       TO WS-CNT-EMIT-VAL
           PERFORM 9031-EMIT-COUNT

           STRING '}' DELIMITED SIZE
               INTO WS-JSON-LINE WITH POINTER WS-JSON-PTR
           END-STRING
           WRITE JSONOUT-REC FROM WS-JSON-LINE.

      *----------------------------------------------------------------*
       9031-EMIT-COUNT.
      *----------------------------------------------------------------*
           MOVE WS-CNT-EMIT-VAL TO WS-NUM-EDIT
           IF WS-CNT-EMIT-FIRST = 'Y'
               STRING '"' DELIMITED SIZE
                   INTO WS-JSON-LINE WITH POINTER WS-JSON-PTR
               END-STRING
           ELSE
               STRING ',"' DELIMITED SIZE
                   INTO WS-JSON-LINE WITH POINTER WS-JSON-PTR
               END-STRING
           END-IF
           STRING
               FUNCTION TRIM(WS-CNT-EMIT-KEY TRAILING)  DELIMITED SIZE
               '":'                                     DELIMITED SIZE
               FUNCTION TRIM(WS-NUM-EDIT LEADING)       DELIMITED SIZE
               INTO WS-JSON-LINE
               WITH POINTER WS-JSON-PTR
           END-STRING.

      *----------------------------------------------------------------*
       904-JSON-COMPONENTS.
      *----------------------------------------------------------------*
           MOVE ',"components":[' TO WS-JSON-LINE
           WRITE JSONOUT-REC FROM WS-JSON-LINE

           PERFORM VARYING WS-COMP-IDX
               FROM 1 BY 1
               UNTIL WS-COMP-IDX > WS-COMP-COUNT
               PERFORM 905-EMIT-COMPONENT
           END-PERFORM.

      *----------------------------------------------------------------*
       905-EMIT-COMPONENT.
      *----------------------------------------------------------------*
           MOVE SPACES TO WS-JSON-LINE
           MOVE 1 TO WS-JSON-PTR
           STRING
               '{"name":"'                              DELIMITED SIZE
               WCE-NAME(WS-COMP-IDX)                    DELIMITED SPACE
               '","type":"'                             DELIMITED SIZE
               WCE-TYPE(WS-COMP-IDX)                    DELIMITED SIZE
               '","category":"'                         DELIMITED SIZE
               FUNCTION TRIM(WCE-CATEGORY(WS-COMP-IDX)
                             TRAILING)                  DELIMITED SIZE
               '","package":"'                          DELIMITED SIZE
               WCE-PACKAGE(WS-COMP-IDX)                 DELIMITED SPACE
               '","status":"'                           DELIMITED SIZE
               WCE-STATUS(WS-COMP-IDX)                  DELIMITED SPACE
               '","github_path":"'                      DELIMITED SIZE
               FUNCTION TRIM(WCE-GITHUB-DIR(WS-COMP-IDX)
                             TRAILING)                  DELIMITED SIZE
               '"}'                                     DELIMITED SIZE
               INTO WS-JSON-LINE
               WITH POINTER WS-JSON-PTR
           END-STRING
           IF WS-COMP-IDX < WS-COMP-COUNT
               STRING ',' DELIMITED SIZE
                   INTO WS-JSON-LINE
                   WITH POINTER WS-JSON-PTR
               END-STRING
           END-IF
           WRITE JSONOUT-REC FROM WS-JSON-LINE.

      *----------------------------------------------------------------*
       906-JSON-DEPENDENCIES.
      *----------------------------------------------------------------*
           MOVE '],"dependencies":[' TO WS-JSON-LINE
           WRITE JSONOUT-REC FROM WS-JSON-LINE

           PERFORM VARYING WS-DEP-IDX
               FROM 1 BY 1
               UNTIL WS-DEP-IDX > WS-DEP-COUNT
               PERFORM 907-EMIT-DEPENDENCY
           END-PERFORM.

      *----------------------------------------------------------------*
       907-EMIT-DEPENDENCY.
      *----------------------------------------------------------------*
           MOVE SPACES TO WS-JSON-LINE
           MOVE 1 TO WS-JSON-PTR
           STRING
               '{"from":"'                            DELIMITED SIZE
               WDE-FROM-NAME(WS-DEP-IDX)              DELIMITED SPACE
               '","from_type":"'                      DELIMITED SIZE
               WDE-FROM-TYPE(WS-DEP-IDX)              DELIMITED SIZE
               '","to":"'                             DELIMITED SIZE
               WDE-TO-NAME(WS-DEP-IDX)                DELIMITED SPACE
               '","to_type":"'                        DELIMITED SIZE
               WDE-TO-TYPE(WS-DEP-IDX)                DELIMITED SIZE
               '","dep_type":"'                       DELIMITED SIZE
               FUNCTION TRIM(WDE-DEP-TYPE(WS-DEP-IDX)
                             TRAILING)                DELIMITED SIZE
               '"}'                                   DELIMITED SIZE
               INTO WS-JSON-LINE
               WITH POINTER WS-JSON-PTR
           END-STRING
           IF WS-DEP-IDX < WS-DEP-COUNT
               STRING ',' DELIMITED SIZE
                   INTO WS-JSON-LINE
                   WITH POINTER WS-JSON-PTR
               END-STRING
           END-IF
           WRITE JSONOUT-REC FROM WS-JSON-LINE.

      *----------------------------------------------------------------*
       908-JSON-CLOSE.
      *----------------------------------------------------------------*
           MOVE ']}' TO WS-JSON-LINE
           WRITE JSONOUT-REC FROM WS-JSON-LINE.

      *================================================================*
      * 999 - TERMINATE                                                *
      *================================================================*
       999-TERMINATE.
      *----------------------------------------------------------------*
           DISPLAY '** SCAN COMPLETE **'
           DISPLAY '   TOTAL COMPONENTS  : ' WS-CNT-TOTAL
           DISPLAY '   COBOL PROGRAMS    : ' WS-CNT-COBOL
           DISPLAY '   COPYBOOKS         : ' WS-CNT-COPY
           DISPLAY '   JCL JOBS          : ' WS-CNT-JCL
           DISPLAY '   JCL PROCS         : ' WS-CNT-PROC
           DISPLAY '   PL/I PROGRAMS     : ' WS-CNT-PLI
           DISPLAY '   ASSEMBLER         : ' WS-CNT-ASM
           DISPLAY '   REXX SCRIPTS      : ' WS-CNT-REXX
           DISPLAY '   CLIST             : ' WS-CNT-CLIST
           DISPLAY '   OTHER             : ' WS-CNT-OTHER
           DISPLAY '   TOTAL DEPS        : ' WS-DEP-COUNT

           IF WS-PARM-DOT-OUT = 'Y'
               DISPLAY '   DOT GRAPH OUTPUT  : DOTFILE DD'
           END-IF
           IF WS-PARM-JSON-OUT = 'Y'
               DISPLAY '   JSON MANIFEST     : JSONOUT DD'
           END-IF

           MOVE 'DISCNCT ' TO SER-FUNCTION
           MOVE WS-CONN-HANDLE TO SER-HANDLE
           CALL 'SERXMLRQ' USING WS-SERNET-PLIST

           CLOSE SYSIN-FILE
                 ZMFCONN-FILE
                 RPTCAT-FILE
                 DOTFILE-FILE
                 JSONOUT-FILE

           MOVE WS-RETURN-CODE TO RETURN-CODE.

      *----------------------------------------------------------------*
       990-ABEND.
      *----------------------------------------------------------------*
           DISPLAY '** CMZSCNR ABENDING - CODE: U' WS-ABEND-CODE
           CALL 'CEE3ABD' USING WS-ABEND-CODE
           STOP RUN.

      *================================================================*
      * END OF CMZSCNR                                                 *
      *================================================================*
