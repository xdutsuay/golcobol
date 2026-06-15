      *================================================================*
      * PROGRAM:    CMZSRCCB                                           *
      * PURPOSE:    COBOL SOURCE SCANNER SUBPROGRAM                    *
      *             PARSES RETRIEVED SOURCE LINES AND EXTRACTS:        *
      *               CALL 'PGM'     -> PROGRAM CALL DEPENDENCY        *
      *               COPY BOOKNAME  -> COPYBOOK DEPENDENCY            *
      *               EXEC CICS      -> CICS DEPENDENCY FLAG           *
      *               EXEC SQL       -> DB2 DEPENDENCY FLAG            *
      *             CALLED BY CMZSCNR PARA 460-SCAN-COBOL-SOURCE       *
      *                                                                *
      * PARMS:                                                         *
      *   P-SOURCE-BUF  PIC X(32768) - SOURCE BUFFER FROM SERNET      *
      *   P-PARSE-POS   PIC S9(8) COMP - CURRENT POSITION (UPDATED)   *
      *   P-COMP-NAME   PIC X(8)       - OWNING COMPONENT NAME        *
      *   P-DEP-TABLE                  - DEPENDENCY TABLE (SHARED)    *
      *   P-DEP-COUNT   PIC S9(8) COMP - COUNT (UPDATED)              *
      *   P-RC          PIC S9(8) COMP - 0=MORE, 8=EOF                *
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. CMZSRCCB.

       ENVIRONMENT DIVISION.
       DATA DIVISION.
       WORKING-STORAGE SECTION.

       01  WS-LINE                PIC X(80)  VALUE SPACES.
       01  WS-TOKEN               PIC X(32)  VALUE SPACES.
       01  WS-DEPNAME             PIC X(8)   VALUE SPACES.
       01  WS-POS                 PIC S9(8) COMP VALUE ZEROES.
       01  WS-LINE-END            PIC S9(8) COMP VALUE ZEROES.
       01  WS-FOUND               PIC X(1)   VALUE 'N'.
       01  WS-CALL-LIT            PIC X(6)   VALUE 'CALL '''.
       01  WS-COPY-LIT            PIC X(5)   VALUE 'COPY '.
       01  WS-EXEC-CICS           PIC X(9)   VALUE 'EXEC CICS'.
       01  WS-EXEC-SQL            PIC X(8)   VALUE 'EXEC SQL'.

       LINKAGE SECTION.
       01  P-SOURCE-BUF           PIC X(32768).
       01  P-PARSE-POS            PIC S9(8) COMP.
       01  P-COMP-NAME            PIC X(8).

       01  P-DEP-TABLE.
           05  P-DEP-MAX          PIC S9(8) COMP.
           05  P-DEP-COUNT        PIC S9(8) COMP.
           05  P-DEP-ENTRY        OCCURS 200000 TIMES
                                  INDEXED BY P-DEP-IDX.
               10  P-FROM-NAME    PIC X(8).
               10  P-FROM-TYPE    PIC X(3).
               10  P-TO-NAME      PIC X(8).
               10  P-TO-TYPE      PIC X(3).
               10  P-DEP-TYPE     PIC X(6).

       01  P-RC                   PIC S9(8) COMP.

       PROCEDURE DIVISION USING
           P-SOURCE-BUF P-PARSE-POS P-COMP-NAME
           P-DEP-TABLE P-RC.

       000-MAIN.
           MOVE P-PARSE-POS TO WS-POS
           MOVE 0 TO P-RC

           PERFORM 100-GET-NEXT-LINE

           IF P-RC = 8
               GOBACK
           END-IF

           PERFORM 200-SCAN-LINE

           MOVE WS-POS TO P-PARSE-POS
           GOBACK.

       100-GET-NEXT-LINE.
           MOVE SPACES TO WS-LINE
           COMPUTE WS-LINE-END = WS-POS + 79
           IF WS-POS > FUNCTION LENGTH(P-SOURCE-BUF)
               MOVE 8 TO P-RC
           ELSE
               MOVE P-SOURCE-BUF(WS-POS:80) TO WS-LINE
               ADD 80 TO WS-POS
           END-IF.

       200-SCAN-LINE.
      *    SKIP COMMENT LINES (COL 7 = *)                              *
           IF WS-LINE(7:1) = '*'
               NEXT SENTENCE
           ELSE
               PERFORM 210-CHECK-CALL
               PERFORM 220-CHECK-COPY
               PERFORM 230-CHECK-EXEC
           END-IF.

       210-CHECK-CALL.
           IF WS-LINE(12:6) = WS-CALL-LIT
               UNSTRING WS-LINE(18:80) DELIMITED BY "'"
                   INTO WS-DEPNAME
               END-UNSTRING
               IF WS-DEPNAME NOT = SPACES
                   PERFORM 300-ADD-DEPENDENCY-CALL
               END-IF
           END-IF.

       220-CHECK-COPY.
           IF WS-LINE(12:5) = WS-COPY-LIT
               UNSTRING WS-LINE(17:80) DELIMITED BY SPACE OR '.'
                   INTO WS-DEPNAME
               END-UNSTRING
               IF WS-DEPNAME NOT = SPACES
                   PERFORM 310-ADD-DEPENDENCY-COPY
               END-IF
           END-IF.

       230-CHECK-EXEC.
           EVALUATE TRUE
               WHEN WS-LINE(12:9) = WS-EXEC-CICS
                   MOVE 'CICSDEP ' TO WS-DEPNAME
                   PERFORM 320-ADD-DEPENDENCY-EXEC
               WHEN WS-LINE(12:8) = WS-EXEC-SQL
                   MOVE 'DB2DEP  ' TO WS-DEPNAME
                   PERFORM 320-ADD-DEPENDENCY-EXEC
               WHEN OTHER
                   NEXT SENTENCE
           END-EVALUATE.

       300-ADD-DEPENDENCY-CALL.
           ADD 1 TO P-DEP-COUNT
           SET P-DEP-IDX TO P-DEP-COUNT
           MOVE P-COMP-NAME TO P-FROM-NAME(P-DEP-IDX)
           MOVE 'COB'       TO P-FROM-TYPE(P-DEP-IDX)
           MOVE WS-DEPNAME  TO P-TO-NAME(P-DEP-IDX)
           MOVE 'COB'       TO P-TO-TYPE(P-DEP-IDX)
           MOVE 'CALL  '    TO P-DEP-TYPE(P-DEP-IDX).

       310-ADD-DEPENDENCY-COPY.
           ADD 1 TO P-DEP-COUNT
           SET P-DEP-IDX TO P-DEP-COUNT
           MOVE P-COMP-NAME TO P-FROM-NAME(P-DEP-IDX)
           MOVE 'COB'       TO P-FROM-TYPE(P-DEP-IDX)
           MOVE WS-DEPNAME  TO P-TO-NAME(P-DEP-IDX)
           MOVE 'CPY'       TO P-TO-TYPE(P-DEP-IDX)
           MOVE 'COPY  '    TO P-DEP-TYPE(P-DEP-IDX).

       320-ADD-DEPENDENCY-EXEC.
           ADD 1 TO P-DEP-COUNT
           SET P-DEP-IDX TO P-DEP-COUNT
           MOVE P-COMP-NAME TO P-FROM-NAME(P-DEP-IDX)
           MOVE 'COB'       TO P-FROM-TYPE(P-DEP-IDX)
           MOVE WS-DEPNAME  TO P-TO-NAME(P-DEP-IDX)
           MOVE 'SYS'       TO P-TO-TYPE(P-DEP-IDX)
           MOVE 'EXEC  '    TO P-DEP-TYPE(P-DEP-IDX).
