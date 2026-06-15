      *================================================================*
      * PROGRAM:    CMZXMLPK                                           *
      * AUTHOR:     KAUSTUBH TRIPATHI                                  *
      * DATE:       2026-06-10                                         *
      *                                                                *
      * PURPOSE:    XML PACKAGE LIST PARSER SUBPROGRAM                 *
      *             ITERATIVE SCAN OF CMN8700I (SERVICE 8700) RESPONSE.*
      *             ON EACH CALL ADVANCES P-PARSE-POS THROUGH THE BUF, *
      *             EXTRACTS THE NEXT <packageId> AND <status> INTO    *
      *             OUT PARAMETERS, AND RETURNS RC=0 OR RC=8 (EOF).    *
      *             CALLED BY CMZSCNR PARA 431-EXTRACT-PACKAGES.       *
      *                                                                *
      * NOTE:       LIGHTWEIGHT TAG SCANNER (NO XML DOM). PRODUCTION   *
      *             MAY SUBSTITUTE XMLPARSE INTRINSIC OR HWTJXMLP.     *
      *             TOLERATES IBM-1047 ENCODING AND X'25' LINE BREAKS. *
      *                                                                *
      * PARMS:                                                         *
      *   P-SOURCE-BUF   PIC X(32768)   - 8700 RESPONSE XML            *
      *   P-PARSE-POS    PIC S9(8) COMP - CURSOR, IN/OUT               *
      *   P-PACKAGE      PIC X(10)      - OUT: PACKAGE ID              *
      *   P-STATUS       PIC X(10)      - OUT: PACKAGE STATUS          *
      *   P-RC           PIC S9(8) COMP - OUT: 0=FOUND, 8=EOF, 12=PARSE*
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. CMZXMLPK.

       ENVIRONMENT DIVISION.
       DATA DIVISION.
       WORKING-STORAGE SECTION.

       01  WS-BUF-LEN             PIC S9(8) COMP VALUE 32768.
       01  WS-CURSOR              PIC S9(8) COMP VALUE ZEROES.
       01  WS-TAG-START           PIC S9(8) COMP VALUE ZEROES.
       01  WS-TAG-END             PIC S9(8) COMP VALUE ZEROES.
       01  WS-IDX                 PIC S9(8) COMP VALUE ZEROES.

       01  WS-OPEN-PKG            PIC X(9)  VALUE '<package>'.
       01  WS-CLOSE-PKG           PIC X(10) VALUE '</package>'.
       01  WS-OPEN-PKGID          PIC X(11) VALUE '<packageId>'.
       01  WS-CLOSE-PKGID         PIC X(12) VALUE '</packageId>'.
       01  WS-OPEN-STATUS         PIC X(11) VALUE '<pkgStatus>'.
       01  WS-CLOSE-STATUS        PIC X(12) VALUE '</pkgStatus>'.

       01  WS-VAL-LEN             PIC S9(8) COMP VALUE ZEROES.

       LINKAGE SECTION.
       01  P-SOURCE-BUF           PIC X(32768).
       01  P-PARSE-POS            PIC S9(8) COMP.
       01  P-PACKAGE              PIC X(10).
       01  P-STATUS               PIC X(10).
       01  P-RC                   PIC S9(8) COMP.

       PROCEDURE DIVISION USING
           P-SOURCE-BUF P-PARSE-POS P-PACKAGE P-STATUS P-RC.

       000-MAIN.
           MOVE 0       TO P-RC
           MOVE SPACES  TO P-PACKAGE
           MOVE SPACES  TO P-STATUS
           MOVE P-PARSE-POS TO WS-CURSOR
           IF WS-CURSOR < 1
               MOVE 1 TO WS-CURSOR
           END-IF

      *    FIND NEXT <package> CONTAINER FROM CURSOR                   *
           PERFORM 100-FIND-OPEN-PACKAGE
           IF P-RC = 8
               GOBACK
           END-IF

      *    EXTRACT <packageId>...</packageId> WITHIN PACKAGE BLOCK     *
           PERFORM 200-EXTRACT-PACKAGE-ID

      *    EXTRACT <pkgStatus>...</pkgStatus> WITHIN PACKAGE BLOCK     *
           PERFORM 300-EXTRACT-STATUS

      *    ADVANCE CURSOR PAST CLOSING </package>                      *
           PERFORM 400-ADVANCE-PAST-CLOSE

           MOVE WS-CURSOR TO P-PARSE-POS
           GOBACK.

      *----------------------------------------------------------------*
       100-FIND-OPEN-PACKAGE.
      *----------------------------------------------------------------*
           MOVE 0 TO WS-TAG-START
           PERFORM VARYING WS-IDX FROM WS-CURSOR BY 1
               UNTIL WS-IDX > WS-BUF-LEN - 9
                  OR WS-TAG-START NOT = 0
               IF P-SOURCE-BUF(WS-IDX:9) = WS-OPEN-PKG
                   MOVE WS-IDX TO WS-TAG-START
               END-IF
           END-PERFORM
           IF WS-TAG-START = 0
               MOVE 8 TO P-RC
           ELSE
               COMPUTE WS-CURSOR = WS-TAG-START + 9
           END-IF.

      *----------------------------------------------------------------*
       200-EXTRACT-PACKAGE-ID.
      *----------------------------------------------------------------*
           MOVE 0 TO WS-TAG-START
           PERFORM VARYING WS-IDX FROM WS-CURSOR BY 1
               UNTIL WS-IDX > WS-BUF-LEN - 11
                  OR WS-TAG-START NOT = 0
               IF P-SOURCE-BUF(WS-IDX:11) = WS-OPEN-PKGID
                   MOVE WS-IDX TO WS-TAG-START
               END-IF
           END-PERFORM
           IF WS-TAG-START = 0
               EXIT PARAGRAPH
           END-IF
           COMPUTE WS-TAG-START = WS-TAG-START + 11
           MOVE 0 TO WS-TAG-END
           PERFORM VARYING WS-IDX FROM WS-TAG-START BY 1
               UNTIL WS-IDX > WS-BUF-LEN - 12
                  OR WS-TAG-END NOT = 0
               IF P-SOURCE-BUF(WS-IDX:12) = WS-CLOSE-PKGID
                   MOVE WS-IDX TO WS-TAG-END
               END-IF
           END-PERFORM
           IF WS-TAG-END = 0
               EXIT PARAGRAPH
           END-IF
           COMPUTE WS-VAL-LEN = WS-TAG-END - WS-TAG-START
           IF WS-VAL-LEN > 10
               MOVE 10 TO WS-VAL-LEN
           END-IF
           IF WS-VAL-LEN > 0
               MOVE P-SOURCE-BUF(WS-TAG-START:WS-VAL-LEN)
                   TO P-PACKAGE
           END-IF.

      *----------------------------------------------------------------*
       300-EXTRACT-STATUS.
      *----------------------------------------------------------------*
           MOVE 0 TO WS-TAG-START
           PERFORM VARYING WS-IDX FROM WS-CURSOR BY 1
               UNTIL WS-IDX > WS-BUF-LEN - 11
                  OR WS-TAG-START NOT = 0
               IF P-SOURCE-BUF(WS-IDX:11) = WS-OPEN-STATUS
                   MOVE WS-IDX TO WS-TAG-START
               END-IF
           END-PERFORM
           IF WS-TAG-START = 0
               EXIT PARAGRAPH
           END-IF
           COMPUTE WS-TAG-START = WS-TAG-START + 11
           MOVE 0 TO WS-TAG-END
           PERFORM VARYING WS-IDX FROM WS-TAG-START BY 1
               UNTIL WS-IDX > WS-BUF-LEN - 12
                  OR WS-TAG-END NOT = 0
               IF P-SOURCE-BUF(WS-IDX:12) = WS-CLOSE-STATUS
                   MOVE WS-IDX TO WS-TAG-END
               END-IF
           END-PERFORM
           IF WS-TAG-END = 0
               EXIT PARAGRAPH
           END-IF
           COMPUTE WS-VAL-LEN = WS-TAG-END - WS-TAG-START
           IF WS-VAL-LEN > 10
               MOVE 10 TO WS-VAL-LEN
           END-IF
           IF WS-VAL-LEN > 0
               MOVE P-SOURCE-BUF(WS-TAG-START:WS-VAL-LEN)
                   TO P-STATUS
           END-IF.

      *----------------------------------------------------------------*
       400-ADVANCE-PAST-CLOSE.
      *----------------------------------------------------------------*
           MOVE 0 TO WS-TAG-END
           PERFORM VARYING WS-IDX FROM WS-CURSOR BY 1
               UNTIL WS-IDX > WS-BUF-LEN - 10
                  OR WS-TAG-END NOT = 0
               IF P-SOURCE-BUF(WS-IDX:10) = WS-CLOSE-PKG
                   MOVE WS-IDX TO WS-TAG-END
               END-IF
           END-PERFORM
           IF WS-TAG-END = 0
               COMPUTE WS-CURSOR = WS-BUF-LEN + 1
           ELSE
               COMPUTE WS-CURSOR = WS-TAG-END + 10
           END-IF.

      *================================================================*
      * END OF CMZXMLPK                                                *
      *================================================================*
