      *================================================================*
      * PROGRAM:    CMZSRCAS                                           *
      * AUTHOR:     KAUSTUBH TRIPATHI                                  *
      * DATE:       2026-06-10                                         *
      *                                                                *
      * PURPOSE:    HLASM SOURCE SCANNER SUBPROGRAM                    *
      *             SCANS 80-COL ASSEMBLER RECORDS PACKED INTO         *
      *             P-SOURCE-BUF BY CMZXMLSRC. EXTRACTS:               *
      *               CALL  pgmname   -> CALL DEPENDENCY               *
      *               COPY  member    -> COPY (MACRO) DEPENDENCY       *
      *             COMMENT LINES (COL 1 = '*') ARE SKIPPED.           *
      *             CALLED BY CMZSCNR PARA 490-SCAN-ASM-SOURCE.        *
      *                                                                *
      * PARMS:                                                         *
      *   P-SOURCE-BUF  PIC X(32768)   - 80-COL RECORDS PACKED         *
      *   P-COMP-NAME   PIC X(8)       - OWNING COMPONENT NAME         *
      *   P-DEP-TABLE                  - SHARED DEPENDENCY TABLE       *
      *   P-RC          PIC S9(8) COMP - OUT: 0=OK                     *
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. CMZSRCAS.

       ENVIRONMENT DIVISION.
       DATA DIVISION.
       WORKING-STORAGE SECTION.

       01  WS-LINE                PIC X(80)  VALUE SPACES.
       01  WS-DEPNAME             PIC X(8)   VALUE SPACES.
       01  WS-POS                 PIC S9(8) COMP VALUE ZEROES.
       01  WS-BUF-LEN             PIC S9(8) COMP VALUE 32768.
       01  WS-SCAN                PIC S9(8) COMP VALUE ZEROES.
       01  WS-CALL-AT             PIC S9(8) COMP VALUE ZEROES.
       01  WS-COPY-AT             PIC S9(8) COMP VALUE ZEROES.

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

               IF WS-LINE(1:1) NOT = '*'
               AND WS-LINE NOT = SPACES
                   PERFORM 100-CHECK-CALL
                   PERFORM 200-CHECK-COPY
               END-IF
           END-PERFORM
           GOBACK.

      *----------------------------------------------------------------*
       100-CHECK-CALL.
      *----------------------------------------------------------------*
      *    HLASM: optional label, then operation 'CALL', then operand. *
      *    LOOK FOR ' CALL '  ANYWHERE IN COLS 1-71.                   *
      *----------------------------------------------------------------*
           MOVE 0 TO WS-CALL-AT
           PERFORM VARYING WS-SCAN FROM 1 BY 1
               UNTIL WS-SCAN > 65
                  OR WS-CALL-AT NOT = 0
               IF WS-LINE(WS-SCAN:6) = ' CALL '
                   MOVE WS-SCAN TO WS-CALL-AT
               END-IF
           END-PERFORM
           IF WS-CALL-AT = 0
               EXIT PARAGRAPH
           END-IF
           COMPUTE WS-SCAN = WS-CALL-AT + 6
           IF WS-SCAN > 71
               EXIT PARAGRAPH
           END-IF
           MOVE SPACES TO WS-DEPNAME
           UNSTRING WS-LINE(WS-SCAN:72)
               DELIMITED BY ALL SPACES OR ',' OR '('
               INTO WS-DEPNAME
           END-UNSTRING
           IF WS-DEPNAME NOT = SPACES
               PERFORM 300-ADD-CALL-DEP
           END-IF.

      *----------------------------------------------------------------*
       200-CHECK-COPY.
      *----------------------------------------------------------------*
      *    HLASM: optional label, then operation 'COPY', then member.  *
      *    LOOK FOR ' COPY '  ANYWHERE IN COLS 1-71.                   *
      *----------------------------------------------------------------*
           MOVE 0 TO WS-COPY-AT
           PERFORM VARYING WS-SCAN FROM 1 BY 1
               UNTIL WS-SCAN > 65
                  OR WS-COPY-AT NOT = 0
               IF WS-LINE(WS-SCAN:6) = ' COPY '
                   MOVE WS-SCAN TO WS-COPY-AT
               END-IF
           END-PERFORM
           IF WS-COPY-AT = 0
               EXIT PARAGRAPH
           END-IF
           COMPUTE WS-SCAN = WS-COPY-AT + 6
           IF WS-SCAN > 71
               EXIT PARAGRAPH
           END-IF
           MOVE SPACES TO WS-DEPNAME
           UNSTRING WS-LINE(WS-SCAN:72)
               DELIMITED BY ALL SPACES OR ',' OR '('
               INTO WS-DEPNAME
           END-UNSTRING
           IF WS-DEPNAME NOT = SPACES
               PERFORM 310-ADD-COPY-DEP
           END-IF.

      *----------------------------------------------------------------*
       300-ADD-CALL-DEP.
      *----------------------------------------------------------------*
           ADD 1 TO P-DEP-COUNT
           SET P-DEP-IDX TO P-DEP-COUNT
           MOVE P-COMP-NAME TO P-FROM-NAME(P-DEP-IDX)
           MOVE 'ASM'       TO P-FROM-TYPE(P-DEP-IDX)
           MOVE WS-DEPNAME  TO P-TO-NAME(P-DEP-IDX)
           MOVE 'ASM'       TO P-TO-TYPE(P-DEP-IDX)
           MOVE 'CALL  '    TO P-DEP-TYPE(P-DEP-IDX).

      *----------------------------------------------------------------*
       310-ADD-COPY-DEP.
      *----------------------------------------------------------------*
           ADD 1 TO P-DEP-COUNT
           SET P-DEP-IDX TO P-DEP-COUNT
           MOVE P-COMP-NAME TO P-FROM-NAME(P-DEP-IDX)
           MOVE 'ASM'       TO P-FROM-TYPE(P-DEP-IDX)
           MOVE WS-DEPNAME  TO P-TO-NAME(P-DEP-IDX)
           MOVE 'CPY'       TO P-TO-TYPE(P-DEP-IDX)
           MOVE 'COPY  '    TO P-DEP-TYPE(P-DEP-IDX).

      *================================================================*
      * END OF CMZSRCAS                                                *
      *================================================================*
