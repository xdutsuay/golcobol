      *================================================================*
      * PROGRAM:    CMZXMLCP                                           *
      * AUTHOR:     KAUSTUBH TRIPATHI                                  *
      * DATE:       2026-06-10                                         *
      *                                                                *
      * PURPOSE:    XML COMPONENT LIST PARSER SUBPROGRAM               *
      *             PARSES CMN8500I (SERVICE 8500) RESPONSE FOR ONE    *
      *             PACKAGE IN ONE SHOT, APPENDING EVERY <component>   *
      *             ENTRY TO THE CALLER'S COMPONENT TABLE.             *
      *             CALLED BY CMZSCNR PARA 437-PARSE-COMP-RESPONSE.    *
      *                                                                *
      * PARMS:                                                         *
      *   P-SOURCE-BUF  PIC X(32768)    - 8500 RESPONSE XML            *
      *   P-COMP-TABLE                  - SHARED COMPONENT TABLE       *
      *   P-COMP-COUNT  PIC S9(8) COMP  - IN/OUT INDEX (ALIASED INSIDE *
      *                                   THE TABLE GROUP)             *
      *   P-PACKAGE     PIC X(10)       - PACKAGE STAMP FOR EACH ROW   *
      *   P-RC          PIC S9(8) COMP  - OUT: 0=OK, 4=TRUNCATED,      *
      *                                        8=NO COMPONENTS         *
      *                                                                *
      * NOTE:       LEAVES WCE-CATEGORY AND WCE-GITHUB-DIR EMPTY -     *
      *             CMZSCNR 600-CATEGORISE FILLS THEM AFTER RETURN.    *
      *             OVERFLOW IS CHECKED BY CALLER (WS-COMP-MAX).       *
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. CMZXMLCP.

       ENVIRONMENT DIVISION.
       DATA DIVISION.
       WORKING-STORAGE SECTION.

       01  WS-BUF-LEN             PIC S9(8) COMP VALUE 32768.
       01  WS-CURSOR              PIC S9(8) COMP VALUE ZEROES.
       01  WS-TAG-START           PIC S9(8) COMP VALUE ZEROES.
       01  WS-TAG-END             PIC S9(8) COMP VALUE ZEROES.
       01  WS-COMP-BLOCK-END      PIC S9(8) COMP VALUE ZEROES.
       01  WS-IDX                 PIC S9(8) COMP VALUE ZEROES.
       01  WS-VAL-LEN             PIC S9(8) COMP VALUE ZEROES.

       01  WS-OPEN-COMP           PIC X(11) VALUE '<component>'.
       01  WS-CLOSE-COMP          PIC X(12) VALUE '</component>'.
       01  WS-OPEN-NAME           PIC X(6)  VALUE '<name>'.
       01  WS-CLOSE-NAME          PIC X(7)  VALUE '</name>'.
       01  WS-OPEN-TYPE           PIC X(6)  VALUE '<type>'.
       01  WS-CLOSE-TYPE          PIC X(7)  VALUE '</type>'.
       01  WS-OPEN-STATUS         PIC X(8)  VALUE '<status>'.
       01  WS-CLOSE-STATUS        PIC X(9)  VALUE '</status>'.

       01  WS-CUR-NAME            PIC X(8)  VALUE SPACES.
       01  WS-CUR-TYPE            PIC X(3)  VALUE SPACES.
       01  WS-CUR-STATUS          PIC X(10) VALUE SPACES.
       01  WS-RAW-TYPE            PIC X(16) VALUE SPACES.
       01  WS-FOUND               PIC X(1)  VALUE 'N'.

       LINKAGE SECTION.

       01  P-SOURCE-BUF           PIC X(32768).

       01  P-COMP-TABLE.
           05  P-COMP-MAX         PIC S9(8) COMP.
           05  P-COMP-CNT-INNER   PIC S9(8) COMP.
           05  P-COMP-ENTRY       OCCURS 50000 TIMES
                                  INDEXED BY P-COMP-IDX.
               10  P-COMP-NAME    PIC X(8).
               10  P-COMP-TYPE    PIC X(3).
               10  P-COMP-PACKAGE PIC X(10).
               10  P-COMP-STATUS  PIC X(10).
               10  P-COMP-CATEGORY    PIC X(20).
               10  P-COMP-GITHUB-DIR  PIC X(60).
               10  P-COMP-DEP-START   PIC S9(8) COMP.
               10  P-COMP-DEP-END     PIC S9(8) COMP.

       01  P-COMP-COUNT           PIC S9(8) COMP.
       01  P-PACKAGE              PIC X(10).
       01  P-RC                   PIC S9(8) COMP.

       PROCEDURE DIVISION USING
           P-SOURCE-BUF P-COMP-TABLE P-COMP-COUNT
           P-PACKAGE P-RC.

       000-MAIN.
           MOVE 0      TO P-RC
           MOVE 1      TO WS-CURSOR
           MOVE 'N'    TO WS-FOUND

           PERFORM 100-FIND-NEXT-COMPONENT
               UNTIL WS-CURSOR > WS-BUF-LEN
                  OR P-COMP-COUNT >= P-COMP-MAX

           IF WS-FOUND = 'N'
               MOVE 8 TO P-RC
           ELSE
               IF P-COMP-COUNT >= P-COMP-MAX
                   MOVE 4 TO P-RC
               END-IF
           END-IF
           GOBACK.

      *----------------------------------------------------------------*
       100-FIND-NEXT-COMPONENT.
      *----------------------------------------------------------------*
      *    SCAN FOR NEXT <component>...</component> BLOCK. ON FIND,    *
      *    EXTRACT NAME/TYPE/STATUS AND APPEND TO TABLE. ADVANCE.      *
      *----------------------------------------------------------------*
           MOVE 0 TO WS-TAG-START
           PERFORM VARYING WS-IDX FROM WS-CURSOR BY 1
               UNTIL WS-IDX > WS-BUF-LEN - 11
                  OR WS-TAG-START NOT = 0
               IF P-SOURCE-BUF(WS-IDX:11) = WS-OPEN-COMP
                   MOVE WS-IDX TO WS-TAG-START
               END-IF
           END-PERFORM
           IF WS-TAG-START = 0
               COMPUTE WS-CURSOR = WS-BUF-LEN + 1
               EXIT PARAGRAPH
           END-IF

           COMPUTE WS-CURSOR = WS-TAG-START + 11

      *    LOCATE CLOSING </component> SO WE BOUND TAG SEARCHES        *
           MOVE 0 TO WS-COMP-BLOCK-END
           PERFORM VARYING WS-IDX FROM WS-CURSOR BY 1
               UNTIL WS-IDX > WS-BUF-LEN - 12
                  OR WS-COMP-BLOCK-END NOT = 0
               IF P-SOURCE-BUF(WS-IDX:12) = WS-CLOSE-COMP
                   MOVE WS-IDX TO WS-COMP-BLOCK-END
               END-IF
           END-PERFORM
           IF WS-COMP-BLOCK-END = 0
               MOVE WS-BUF-LEN TO WS-COMP-BLOCK-END
           END-IF

           MOVE SPACES TO WS-CUR-NAME
           MOVE SPACES TO WS-CUR-TYPE
           MOVE SPACES TO WS-CUR-STATUS
           MOVE SPACES TO WS-RAW-TYPE

           PERFORM 200-EXTRACT-NAME
           PERFORM 210-EXTRACT-TYPE
           PERFORM 220-EXTRACT-STATUS

           IF WS-CUR-NAME NOT = SPACES
               PERFORM 300-APPEND-ENTRY
               MOVE 'Y' TO WS-FOUND
           END-IF

           COMPUTE WS-CURSOR = WS-COMP-BLOCK-END + 12.

      *----------------------------------------------------------------*
       200-EXTRACT-NAME.
      *----------------------------------------------------------------*
           MOVE 0 TO WS-TAG-START
           PERFORM VARYING WS-IDX FROM WS-CURSOR BY 1
               UNTIL WS-IDX > WS-COMP-BLOCK-END - 6
                  OR WS-TAG-START NOT = 0
               IF P-SOURCE-BUF(WS-IDX:6) = WS-OPEN-NAME
                   MOVE WS-IDX TO WS-TAG-START
               END-IF
           END-PERFORM
           IF WS-TAG-START = 0
               EXIT PARAGRAPH
           END-IF
           COMPUTE WS-TAG-START = WS-TAG-START + 6
           MOVE 0 TO WS-TAG-END
           PERFORM VARYING WS-IDX FROM WS-TAG-START BY 1
               UNTIL WS-IDX > WS-COMP-BLOCK-END - 7
                  OR WS-TAG-END NOT = 0
               IF P-SOURCE-BUF(WS-IDX:7) = WS-CLOSE-NAME
                   MOVE WS-IDX TO WS-TAG-END
               END-IF
           END-PERFORM
           IF WS-TAG-END = 0
               EXIT PARAGRAPH
           END-IF
           COMPUTE WS-VAL-LEN = WS-TAG-END - WS-TAG-START
           IF WS-VAL-LEN > 8
               MOVE 8 TO WS-VAL-LEN
           END-IF
           IF WS-VAL-LEN > 0
               MOVE P-SOURCE-BUF(WS-TAG-START:WS-VAL-LEN)
                   TO WS-CUR-NAME
           END-IF.

      *----------------------------------------------------------------*
       210-EXTRACT-TYPE.
      *----------------------------------------------------------------*
           MOVE 0 TO WS-TAG-START
           PERFORM VARYING WS-IDX FROM WS-CURSOR BY 1
               UNTIL WS-IDX > WS-COMP-BLOCK-END - 6
                  OR WS-TAG-START NOT = 0
               IF P-SOURCE-BUF(WS-IDX:6) = WS-OPEN-TYPE
                   MOVE WS-IDX TO WS-TAG-START
               END-IF
           END-PERFORM
           IF WS-TAG-START = 0
               MOVE 'OTH' TO WS-CUR-TYPE
               EXIT PARAGRAPH
           END-IF
           COMPUTE WS-TAG-START = WS-TAG-START + 6
           MOVE 0 TO WS-TAG-END
           PERFORM VARYING WS-IDX FROM WS-TAG-START BY 1
               UNTIL WS-IDX > WS-COMP-BLOCK-END - 7
                  OR WS-TAG-END NOT = 0
               IF P-SOURCE-BUF(WS-IDX:7) = WS-CLOSE-TYPE
                   MOVE WS-IDX TO WS-TAG-END
               END-IF
           END-PERFORM
           IF WS-TAG-END = 0
               MOVE 'OTH' TO WS-CUR-TYPE
               EXIT PARAGRAPH
           END-IF
           COMPUTE WS-VAL-LEN = WS-TAG-END - WS-TAG-START
           IF WS-VAL-LEN > 16
               MOVE 16 TO WS-VAL-LEN
           END-IF
           IF WS-VAL-LEN > 0
               MOVE P-SOURCE-BUF(WS-TAG-START:WS-VAL-LEN)
                   TO WS-RAW-TYPE
               PERFORM 215-MAP-TYPE
           ELSE
               MOVE 'OTH' TO WS-CUR-TYPE
           END-IF.

      *----------------------------------------------------------------*
       215-MAP-TYPE.
      *----------------------------------------------------------------*
      *    NORMALISE ZMF COMPONENT TYPE TO 3-CHAR CODE EXPECTED BY     *
      *    CMZSCNR 610-ASSIGN-CATEGORY. UNKNOWNS DEFAULT TO 'OTH'.     *
      *----------------------------------------------------------------*
           EVALUATE WS-RAW-TYPE(1:3)
               WHEN 'COB'  MOVE 'COB' TO WS-CUR-TYPE
               WHEN 'CPY'  MOVE 'CPY' TO WS-CUR-TYPE
               WHEN 'COP'  MOVE 'CPY' TO WS-CUR-TYPE
               WHEN 'JCL'  MOVE 'JCL' TO WS-CUR-TYPE
               WHEN 'PRC'  MOVE 'PRC' TO WS-CUR-TYPE
               WHEN 'PRO'  MOVE 'PRC' TO WS-CUR-TYPE
               WHEN 'PLI'  MOVE 'PLI' TO WS-CUR-TYPE
               WHEN 'ASM'  MOVE 'ASM' TO WS-CUR-TYPE
               WHEN 'REX'  MOVE 'REX' TO WS-CUR-TYPE
               WHEN 'CLT'  MOVE 'CLT' TO WS-CUR-TYPE
               WHEN 'CLI'  MOVE 'CLT' TO WS-CUR-TYPE
               WHEN OTHER  MOVE 'OTH' TO WS-CUR-TYPE
           END-EVALUATE.

      *----------------------------------------------------------------*
       220-EXTRACT-STATUS.
      *----------------------------------------------------------------*
           MOVE 0 TO WS-TAG-START
           PERFORM VARYING WS-IDX FROM WS-CURSOR BY 1
               UNTIL WS-IDX > WS-COMP-BLOCK-END - 8
                  OR WS-TAG-START NOT = 0
               IF P-SOURCE-BUF(WS-IDX:8) = WS-OPEN-STATUS
                   MOVE WS-IDX TO WS-TAG-START
               END-IF
           END-PERFORM
           IF WS-TAG-START = 0
               EXIT PARAGRAPH
           END-IF
           COMPUTE WS-TAG-START = WS-TAG-START + 8
           MOVE 0 TO WS-TAG-END
           PERFORM VARYING WS-IDX FROM WS-TAG-START BY 1
               UNTIL WS-IDX > WS-COMP-BLOCK-END - 9
                  OR WS-TAG-END NOT = 0
               IF P-SOURCE-BUF(WS-IDX:9) = WS-CLOSE-STATUS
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
                   TO WS-CUR-STATUS
           END-IF.

      *----------------------------------------------------------------*
       300-APPEND-ENTRY.
      *----------------------------------------------------------------*
           IF P-COMP-COUNT >= P-COMP-MAX
               EXIT PARAGRAPH
           END-IF
           ADD 1 TO P-COMP-COUNT
           SET P-COMP-IDX TO P-COMP-COUNT
           MOVE WS-CUR-NAME    TO P-COMP-NAME(P-COMP-IDX)
           MOVE WS-CUR-TYPE    TO P-COMP-TYPE(P-COMP-IDX)
           MOVE P-PACKAGE      TO P-COMP-PACKAGE(P-COMP-IDX)
           MOVE WS-CUR-STATUS  TO P-COMP-STATUS(P-COMP-IDX)
           MOVE SPACES         TO P-COMP-CATEGORY(P-COMP-IDX)
           MOVE SPACES         TO P-COMP-GITHUB-DIR(P-COMP-IDX)
           MOVE 0              TO P-COMP-DEP-START(P-COMP-IDX)
           MOVE 0              TO P-COMP-DEP-END(P-COMP-IDX).

      *================================================================*
      * END OF CMZXMLCP                                                *
      *================================================================*
