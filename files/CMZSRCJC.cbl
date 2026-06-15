      *================================================================*
      * PROGRAM:    CMZSRCJC                                           *
      * PURPOSE:    JCL SOURCE SCANNER SUBPROGRAM                     *
      *             EXTRACTS PROGRAM AND PROC DEPENDENCIES FROM JCL:  *
      *               EXEC PGM=xxx   -> PROGRAM DEPENDENCY            *
      *               EXEC PROC=xxx  -> PROC DEPENDENCY               *
      *               EXEC xxx       -> PROC DEPENDENCY (SHORT FORM)  *
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. CMZSRCJC.

       ENVIRONMENT DIVISION.
       DATA DIVISION.
       WORKING-STORAGE SECTION.

       01  WS-LINE                PIC X(80)  VALUE SPACES.
       01  WS-DEPNAME             PIC X(8)   VALUE SPACES.
       01  WS-POS                 PIC S9(8) COMP VALUE ZEROES.
       01  WS-SCAN-IDX            PIC S9(8) COMP VALUE ZEROES.
       01  WS-EOF-FLAG            PIC X(1)   VALUE 'N'.

       LINKAGE SECTION.
       01  P-SOURCE-BUF           PIC X(32768).
       01  P-COMP-NAME            PIC X(8).
       01  P-COMP-TYPE            PIC X(3).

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
           P-SOURCE-BUF P-COMP-NAME P-COMP-TYPE
           P-DEP-TABLE P-RC.

       000-MAIN.
           MOVE 0 TO P-RC
           MOVE 1 TO WS-POS

           PERFORM UNTIL WS-POS > FUNCTION LENGTH(P-SOURCE-BUF)
               MOVE P-SOURCE-BUF(WS-POS:80) TO WS-LINE
               ADD 80 TO WS-POS
               IF WS-LINE(1:2) = '//' AND
                  WS-LINE(1:3) NOT = '//*'
                   PERFORM 100-SCAN-JCL-STMT
               END-IF
           END-PERFORM
           GOBACK.

       100-SCAN-JCL-STMT.
      *    //NAME EXEC PGM=xxx                                         *
      *    //NAME EXEC PROC=xxx or //NAME EXEC xxx                     *
           EVALUATE TRUE
               WHEN WS-LINE(12:9) = 'EXEC PGM='
                   UNSTRING WS-LINE(21:8) DELIMITED BY SPACE OR ','
                       INTO WS-DEPNAME
                   END-UNSTRING
                   PERFORM 200-ADD-PGM-DEP

               WHEN WS-LINE(12:10) = 'EXEC PROC='
                   UNSTRING WS-LINE(22:8) DELIMITED BY SPACE OR ','
                       INTO WS-DEPNAME
                   END-UNSTRING
                   PERFORM 210-ADD-PROC-DEP

               WHEN WS-LINE(12:5) = 'EXEC '
               AND WS-LINE(17:4) NOT = 'PGM=' AND
                   WS-LINE(17:5) NOT = 'PROC='
                   UNSTRING WS-LINE(17:8) DELIMITED BY SPACE OR ','
                       INTO WS-DEPNAME
                   END-UNSTRING
                   PERFORM 210-ADD-PROC-DEP
           END-EVALUATE.

       200-ADD-PGM-DEP.
           IF WS-DEPNAME NOT = SPACES
               ADD 1 TO P-DEP-COUNT
               SET P-DEP-IDX TO P-DEP-COUNT
               MOVE P-COMP-NAME TO P-FROM-NAME(P-DEP-IDX)
               MOVE P-COMP-TYPE TO P-FROM-TYPE(P-DEP-IDX)
               MOVE WS-DEPNAME  TO P-TO-NAME(P-DEP-IDX)
               MOVE 'COB'       TO P-TO-TYPE(P-DEP-IDX)
               MOVE 'EXEC  '    TO P-DEP-TYPE(P-DEP-IDX)
           END-IF.

       210-ADD-PROC-DEP.
           IF WS-DEPNAME NOT = SPACES
               ADD 1 TO P-DEP-COUNT
               SET P-DEP-IDX TO P-DEP-COUNT
               MOVE P-COMP-NAME TO P-FROM-NAME(P-DEP-IDX)
               MOVE P-COMP-TYPE TO P-FROM-TYPE(P-DEP-IDX)
               MOVE WS-DEPNAME  TO P-TO-NAME(P-DEP-IDX)
               MOVE 'PRC'       TO P-TO-TYPE(P-DEP-IDX)
               MOVE 'EXEC  '    TO P-DEP-TYPE(P-DEP-IDX)
           END-IF.
