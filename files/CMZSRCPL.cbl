      *================================================================*
      * PROGRAM:    CMZSRCPL                                           *
      * AUTHOR:     KAUSTUBH TRIPATHI                                  *
      * DATE:       2026-06-10                                         *
      *                                                                *
      * PURPOSE:    PL/I SOURCE SCANNER SUBPROGRAM                     *
      *             SCANS RETRIEVED PL/I SOURCE (80-COL RECORDS PACKED *
      *             INTO P-SOURCE-BUF BY CMZXMLSRC) AND APPENDS:       *
      *               CALL pgmname(...)  -> CALL DEPENDENCY            *
      *               %INCLUDE member    -> COPY DEPENDENCY            *
      *             CALLED BY CMZSCNR PARA 480-SCAN-PLI-SOURCE.        *
      *                                                                *
      * PARMS:                                                         *
      *   P-SOURCE-BUF  PIC X(32768)   - 80-COL RECORDS PACKED         *
      *   P-COMP-NAME   PIC X(8)       - OWNING COMPONENT NAME         *
      *   P-DEP-TABLE                  - SHARED DEPENDENCY TABLE       *
      *   P-RC          PIC S9(8) COMP - OUT: 0=OK                     *
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. CMZSRCPL.

       ENVIRONMENT DIVISION.
       DATA DIVISION.
       WORKING-STORAGE SECTION.

       01  WS-LINE                PIC X(80)  VALUE SPACES.
       01  WS-DEPNAME             PIC X(8)   VALUE SPACES.
       01  WS-POS                 PIC S9(8) COMP VALUE ZEROES.
       01  WS-BUF-LEN             PIC S9(8) COMP VALUE 32768.
       01  WS-SCAN                PIC S9(8) COMP VALUE ZEROES.
       01  WS-CALL-AT             PIC S9(8) COMP VALUE ZEROES.
       01  WS-INC-AT              PIC S9(8) COMP VALUE ZEROES.
       01  WS-AFTER               PIC X(72)  VALUE SPACES.

       LINKAGE SECTION.
       01  P-SOURCE-BUF           PIC X(32768).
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
           P-SOURCE-BUF P-COMP-NAME P-DEP-TABLE P-RC.

       000-MAIN.
           MOVE 0 TO P-RC
           MOVE 1 TO WS-POS

           PERFORM UNTIL WS-POS > WS-BUF-LEN
                      OR P-DEP-COUNT >= P-DEP-MAX
               MOVE SPACES TO WS-LINE
               IF WS-POS + 79 <= WS-BUF-LEN
                   MOVE P-SOURCE-BUF(WS-POS:80) TO WS-LINE
               END-IF
               ADD 80 TO WS-POS

      *        SKIP PL/I COMMENT-ONLY OR BLANK LINES                   *
               IF WS-LINE NOT = SPACES
                   PERFORM 100-CHECK-INCLUDE
                   PERFORM 200-CHECK-CALL
               END-IF
           END-PERFORM
           GOBACK.

      *----------------------------------------------------------------*
       100-CHECK-INCLUDE.
      *----------------------------------------------------------------*
      *    PL/I %INCLUDE MEMBER ;     (PREPROCESSOR)                   *
      *----------------------------------------------------------------*
           MOVE 0 TO WS-INC-AT
           PERFORM VARYING WS-SCAN FROM 1 BY 1
               UNTIL WS-SCAN > 72
                  OR WS-INC-AT NOT = 0
               IF WS-LINE(WS-SCAN:8) = '%INCLUDE'
                   MOVE WS-SCAN TO WS-INC-AT
               END-IF
           END-PERFORM
           IF WS-INC-AT = 0
               EXIT PARAGRAPH
           END-IF
           COMPUTE WS-SCAN = WS-INC-AT + 8
           IF WS-SCAN > 73
               EXIT PARAGRAPH
           END-IF
           MOVE SPACES TO WS-DEPNAME
           UNSTRING WS-LINE(WS-SCAN:73)
               DELIMITED BY ALL SPACES OR ';' OR ',' OR '('
               INTO WS-DEPNAME
           END-UNSTRING
           IF WS-DEPNAME NOT = SPACES
               PERFORM 310-ADD-COPY-DEP
           END-IF.

      *----------------------------------------------------------------*
       200-CHECK-CALL.
      *----------------------------------------------------------------*
      *    PL/I  CALL pgmname (...) ;   OR  CALL pgmname ;             *
      *----------------------------------------------------------------*
           MOVE 0 TO WS-CALL-AT
           PERFORM VARYING WS-SCAN FROM 1 BY 1
               UNTIL WS-SCAN > 72
                  OR WS-CALL-AT NOT = 0
               IF WS-LINE(WS-SCAN:5) = 'CALL '
                   MOVE WS-SCAN TO WS-CALL-AT
               END-IF
           END-PERFORM
           IF WS-CALL-AT = 0
               EXIT PARAGRAPH
           END-IF
           COMPUTE WS-SCAN = WS-CALL-AT + 5
           IF WS-SCAN > 73
               EXIT PARAGRAPH
           END-IF
           MOVE SPACES TO WS-DEPNAME
           UNSTRING WS-LINE(WS-SCAN:73)
               DELIMITED BY ALL SPACES OR '(' OR ';' OR ','
               INTO WS-DEPNAME
           END-UNSTRING
           IF WS-DEPNAME NOT = SPACES
               PERFORM 300-ADD-CALL-DEP
           END-IF.

      *----------------------------------------------------------------*
       300-ADD-CALL-DEP.
      *----------------------------------------------------------------*
           ADD 1 TO P-DEP-COUNT
           SET P-DEP-IDX TO P-DEP-COUNT
           MOVE P-COMP-NAME TO P-FROM-NAME(P-DEP-IDX)
           MOVE 'PLI'       TO P-FROM-TYPE(P-DEP-IDX)
           MOVE WS-DEPNAME  TO P-TO-NAME(P-DEP-IDX)
           MOVE 'PLI'       TO P-TO-TYPE(P-DEP-IDX)
           MOVE 'CALL  '    TO P-DEP-TYPE(P-DEP-IDX).

      *----------------------------------------------------------------*
       310-ADD-COPY-DEP.
      *----------------------------------------------------------------*
           ADD 1 TO P-DEP-COUNT
           SET P-DEP-IDX TO P-DEP-COUNT
           MOVE P-COMP-NAME TO P-FROM-NAME(P-DEP-IDX)
           MOVE 'PLI'       TO P-FROM-TYPE(P-DEP-IDX)
           MOVE WS-DEPNAME  TO P-TO-NAME(P-DEP-IDX)
           MOVE 'CPY'       TO P-TO-TYPE(P-DEP-IDX)
           MOVE 'COPY  '    TO P-DEP-TYPE(P-DEP-IDX).

      *================================================================*
      * END OF CMZSRCPL                                                *
      *================================================================*
