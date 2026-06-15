      *================================================================*
      * PROGRAM:    CMZXMLSRC                                          *
      * AUTHOR:     KAUSTUBH TRIPATHI                                  *
      * DATE:       2026-06-10                                         *
      *                                                                *
      * PURPOSE:    SERVICE 8600 SOURCE EXTRACTOR.                     *
      *             TAKES THE CMN8600I XML RESPONSE IN P-SOURCE-BUF    *
      *             AND REPACKS IT IN-PLACE INTO BACK-TO-BACK 80-COL   *
      *             SOURCE RECORDS SO THAT CMZSRCCB / CMZSRCJC /       *
      *             CMZSRCPL / CMZSRCAS CAN SCAN IT AS FLAT SOURCE.    *
      *                                                                *
      *             RECOGNISES TWO COMMON PAYLOAD SHAPES:              *
      *               (1)  <source><line>...80c...</line>...</source>  *
      *               (2)  <source>raw text WITH X'25' (LF)</source>   *
      *                                                                *
      *             IF NO <source> TAG IS FOUND, BUFFER IS LEFT AS-IS  *
      *             AND P-RC=4 IS RETURNED (CALLER MAY STILL ATTEMPT   *
      *             A BEST-EFFORT PARSE).                              *
      *                                                                *
      *             CALLED BY CMZSCNR PARA 456-EXTRACT-SOURCE.         *
      *                                                                *
      * PARMS:                                                         *
      *   P-SOURCE-BUF  PIC X(32768)   - IN: XML, OUT: PACKED SOURCE   *
      *   P-RC          PIC S9(8) COMP - OUT: 0=OK,                    *
      *                                       4=NO <source> TAG,       *
      *                                       8=MALFORMED              *
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. CMZXMLSRC.

       ENVIRONMENT DIVISION.
       DATA DIVISION.
       WORKING-STORAGE SECTION.

       01  WS-BUF-LEN             PIC S9(8) COMP VALUE 32768.
       01  WS-SRC-START           PIC S9(8) COMP VALUE ZEROES.
       01  WS-SRC-END             PIC S9(8) COMP VALUE ZEROES.
       01  WS-IDX                 PIC S9(8) COMP VALUE ZEROES.
       01  WS-CURSOR              PIC S9(8) COMP VALUE ZEROES.
       01  WS-OUT-POS             PIC S9(8) COMP VALUE ZEROES.
       01  WS-LINE-START          PIC S9(8) COMP VALUE ZEROES.
       01  WS-LINE-END            PIC S9(8) COMP VALUE ZEROES.
       01  WS-VAL-LEN             PIC S9(8) COMP VALUE ZEROES.
       01  WS-LINE-FOUND          PIC X(1)   VALUE 'N'.

       01  WS-OPEN-SRC            PIC X(8)  VALUE '<source>'.
       01  WS-CLOSE-SRC           PIC X(9)  VALUE '</source>'.
       01  WS-OPEN-LINE           PIC X(6)  VALUE '<line>'.
       01  WS-CLOSE-LINE          PIC X(7)  VALUE '</line>'.
       01  WS-LF                  PIC X(1)  VALUE X'25'.

       01  WS-OUT-BUF             PIC X(32768) VALUE SPACES.
       01  WS-LINE-WORK           PIC X(80)    VALUE SPACES.

       LINKAGE SECTION.
       01  P-SOURCE-BUF           PIC X(32768).
       01  P-RC                   PIC S9(8) COMP.

       PROCEDURE DIVISION USING
           P-SOURCE-BUF P-RC.

       000-MAIN.
           MOVE 0 TO P-RC
           MOVE SPACES TO WS-OUT-BUF
           MOVE 1 TO WS-OUT-POS

           PERFORM 100-LOCATE-SOURCE-BLOCK
           IF P-RC NOT = 0
               GOBACK
           END-IF

           PERFORM 200-EXTRACT-LINE-TAGS
           IF WS-LINE-FOUND = 'N'
               PERFORM 300-EXTRACT-FROM-RAW-TEXT
           END-IF

           MOVE WS-OUT-BUF TO P-SOURCE-BUF
           GOBACK.

      *----------------------------------------------------------------*
       100-LOCATE-SOURCE-BLOCK.
      *----------------------------------------------------------------*
           MOVE 0 TO WS-SRC-START
           PERFORM VARYING WS-IDX FROM 1 BY 1
               UNTIL WS-IDX > WS-BUF-LEN - 8
                  OR WS-SRC-START NOT = 0
               IF P-SOURCE-BUF(WS-IDX:8) = WS-OPEN-SRC
                   MOVE WS-IDX TO WS-SRC-START
               END-IF
           END-PERFORM
           IF WS-SRC-START = 0
               MOVE 4 TO P-RC
               EXIT PARAGRAPH
           END-IF
           COMPUTE WS-SRC-START = WS-SRC-START + 8

           MOVE 0 TO WS-SRC-END
           PERFORM VARYING WS-IDX FROM WS-SRC-START BY 1
               UNTIL WS-IDX > WS-BUF-LEN - 9
                  OR WS-SRC-END NOT = 0
               IF P-SOURCE-BUF(WS-IDX:9) = WS-CLOSE-SRC
                   MOVE WS-IDX TO WS-SRC-END
               END-IF
           END-PERFORM
           IF WS-SRC-END = 0
               MOVE 8 TO P-RC
           END-IF.

      *----------------------------------------------------------------*
       200-EXTRACT-LINE-TAGS.
      *----------------------------------------------------------------*
      *    REPEATED <line>...</line> ENTRIES INSIDE THE SOURCE BLOCK.  *
      *----------------------------------------------------------------*
           MOVE 'N' TO WS-LINE-FOUND
           MOVE WS-SRC-START TO WS-CURSOR

           PERFORM UNTIL WS-CURSOR >= WS-SRC-END
                      OR WS-OUT-POS + 79 > WS-BUF-LEN
               MOVE 0 TO WS-LINE-START
               PERFORM VARYING WS-IDX FROM WS-CURSOR BY 1
                   UNTIL WS-IDX > WS-SRC-END - 6
                      OR WS-LINE-START NOT = 0
                   IF P-SOURCE-BUF(WS-IDX:6) = WS-OPEN-LINE
                       MOVE WS-IDX TO WS-LINE-START
                   END-IF
               END-PERFORM
               IF WS-LINE-START = 0
                   MOVE WS-SRC-END TO WS-CURSOR
               ELSE
                   COMPUTE WS-LINE-START = WS-LINE-START + 6
                   MOVE 0 TO WS-LINE-END
                   PERFORM VARYING WS-IDX FROM WS-LINE-START BY 1
                       UNTIL WS-IDX > WS-SRC-END - 7
                          OR WS-LINE-END NOT = 0
                       IF P-SOURCE-BUF(WS-IDX:7) = WS-CLOSE-LINE
                           MOVE WS-IDX TO WS-LINE-END
                       END-IF
                   END-PERFORM
                   IF WS-LINE-END = 0
                       MOVE WS-SRC-END TO WS-CURSOR
                   ELSE
                       MOVE 'Y' TO WS-LINE-FOUND
                       COMPUTE WS-VAL-LEN = WS-LINE-END - WS-LINE-START
                       PERFORM 210-EMIT-LINE
                       COMPUTE WS-CURSOR = WS-LINE-END + 7
                   END-IF
               END-IF
           END-PERFORM.

      *----------------------------------------------------------------*
       210-EMIT-LINE.
      *----------------------------------------------------------------*
           MOVE SPACES TO WS-LINE-WORK
           IF WS-VAL-LEN > 80
               MOVE 80 TO WS-VAL-LEN
           END-IF
           IF WS-VAL-LEN > 0
               MOVE P-SOURCE-BUF(WS-LINE-START:WS-VAL-LEN)
                   TO WS-LINE-WORK
           END-IF
           MOVE WS-LINE-WORK TO WS-OUT-BUF(WS-OUT-POS:80)
           ADD 80 TO WS-OUT-POS.

      *----------------------------------------------------------------*
       300-EXTRACT-FROM-RAW-TEXT.
      *----------------------------------------------------------------*
      *    NO <line> WRAPPERS - SPLIT THE <source> CDATA ON X'25' (LF).*
      *----------------------------------------------------------------*
           MOVE WS-SRC-START TO WS-LINE-START
           MOVE WS-SRC-START TO WS-CURSOR

           PERFORM UNTIL WS-CURSOR >= WS-SRC-END
                      OR WS-OUT-POS + 79 > WS-BUF-LEN
               IF P-SOURCE-BUF(WS-CURSOR:1) = WS-LF
                   COMPUTE WS-VAL-LEN = WS-CURSOR - WS-LINE-START
                   PERFORM 310-EMIT-RAW-LINE
                   COMPUTE WS-LINE-START = WS-CURSOR + 1
               END-IF
               ADD 1 TO WS-CURSOR
           END-PERFORM

      *    EMIT TRAILING PARTIAL LINE IF ANY                           *
           IF WS-LINE-START < WS-SRC-END
              AND WS-OUT-POS + 79 <= WS-BUF-LEN
               COMPUTE WS-VAL-LEN = WS-SRC-END - WS-LINE-START
               PERFORM 310-EMIT-RAW-LINE
           END-IF.

      *----------------------------------------------------------------*
       310-EMIT-RAW-LINE.
      *----------------------------------------------------------------*
           MOVE SPACES TO WS-LINE-WORK
           IF WS-VAL-LEN > 80
               MOVE 80 TO WS-VAL-LEN
           END-IF
           IF WS-VAL-LEN > 0
               MOVE P-SOURCE-BUF(WS-LINE-START:WS-VAL-LEN)
                   TO WS-LINE-WORK
           END-IF
           MOVE WS-LINE-WORK TO WS-OUT-BUF(WS-OUT-POS:80)
           ADD 80 TO WS-OUT-POS.

      *================================================================*
      * END OF CMZXMLSRC                                                *
      *================================================================*
