//CMZSCNR  JOB (ACCT),'ZMF CODEBASE SCAN',
//             CLASS=A,MSGCLASS=X,NOTIFY=&SYSUID,
//             MSGLEVEL=(1,1),REGION=512M
//*
//*================================================================*
//* JCL:     CMZSCNR.JCL                                          *
//* PURPOSE: EXECUTE CMZSCNR - CHANGEMAN ZMF CODEBASE SCANNER     *
//*          FOR GITHUB MIGRATION PLANNING                         *
//*                                                                *
//* PREREQS:                                                       *
//*   - CMZSCNR LOAD MODULE IN STEPLIB LOAD LIBRARY               *
//*   - SUBPROGRAMS LINKED INTO THE SAME LOAD MODULE OR DD:       *
//*       CMZSRCCB  - COBOL SOURCE SCANNER                        *
//*       CMZSRCJC  - JCL SOURCE SCANNER                          *
//*       CMZSRCPL  - PL/I SOURCE SCANNER                         *
//*       CMZSRCAS  - HLASM SOURCE SCANNER                        *
//*       CMZXMLPK  - SERVICE 8700 PACKAGE LIST PARSER            *
//*       CMZXMLCP  - SERVICE 8500 COMPONENT LIST PARSER          *
//*       CMZXMLSRC - SERVICE 8600 SOURCE EXTRACTOR               *
//*   - SERXMLRQ SERNET STUB IN STEPLIB                            *
//*   - ZMF REFLECTIVE WORKSPACE / SERNET ACTIVE ON TARGET LPAR   *
//*                                                                *
//* COMPILE+LINK ORDER (SEE files/CMPLNK.JCL OR README):          *
//*   1. IGYCRCTL each .CBL with                                  *
//*        PARM='RENT,RMODE(ANY),AMODE(31),NODYNAM,LIST'          *
//*   2. IEWL link all object decks into                          *
//*        YOUR.CMZSCNR.LOADLIB(CMZSCNR) with                     *
//*        PARM='RENT,RMODE(ANY),AMODE(31),LIST'                  *
//*   3. SERXMLRQ resolves at link time from CMN.SERCOMC.LOADLIB. *
//*================================================================*
//*
//STEP010  EXEC PGM=CMZSCNR,PARM=''
//*
//*--- STEPLIB: SCANNER LOAD MODULES + SERNET STUB ---
//STEPLIB  DD DSN=YOUR.CMZSCNR.LOADLIB,DISP=SHR
//         DD DSN=CMN.SERCOMC.LOADLIB,DISP=SHR
//         DD DSN=CMN.CMNZMF.LOADLIB,DISP=SHR
//*
//*--- SYSIN: CONTROL PARAMETERS ---
//SYSIN    DD *
* CMZSCNR CONTROL PARAMETERS
* APPLICATION CODE (4 CHARS)
APPL=ACCT
* SUBSYSTEM NAME (4 CHARS, OPTIONAL)
SUBSYS=ZMFS
* PACKAGE RANGE (0=ALL)
PKGFROM=0
PKGTO=0
* SCAN DEPENDENCIES Y/N
SCANDEPS=Y
* OUTPUT GRAPHVIZ DOT FILE Y/N
DOTOUT=Y
* OUTPUT JSON MANIFEST Y/N
JSONOUT=Y
* MAX DEPENDENCY DEPTH FOR RECURSIVE SCAN
MAXDEPTH=05
* PACKAGE STATUS FILTER: ALL/DEV/FRZ/APR/DIS/BAS
STATUS=ALL
/*
//*
//*--- ZMFCONN: SERNET CONNECTION CONFIG ---
//ZMFCONN  DD *
* SERNET/ZMF CONNECTION PARAMETERS
LPAR=SYSA
PORT=06060
USERID=ZMFADMIN
PASSWORD=YOURPASS
/*
//*
//*--- RPTCAT: CATEGORISATION REPORT (133 CHAR SYSOUT) ---
//RPTCAT   DD SYSOUT=*,DCB=(RECFM=FBA,LRECL=133,BLKSIZE=13300)
//*
//*--- DOTFILE: GRAPHVIZ DOT OUTPUT ---
//DOTFILE  DD DSN=&&DOTFILE,DISP=(NEW,PASS),
//         UNIT=SYSDA,SPACE=(CYL,(10,5)),
//         DCB=(RECFM=FB,LRECL=200,BLKSIZE=20000)
//*
//*--- JSONOUT: JSON MANIFEST OUTPUT ---
//JSONOUT  DD DSN=&&JSONOUT,DISP=(NEW,PASS),
//         UNIT=SYSDA,SPACE=(CYL,(10,5)),
//         DCB=(RECFM=FB,LRECL=200,BLKSIZE=20000)
//*
//*--- SYSPRINT/SYSOUT ---
//SYSPRINT DD SYSOUT=*
//SYSOUT   DD SYSOUT=*
//CEEDUMP  DD SYSOUT=*
//SYSUDUMP DD SYSOUT=*
//*
//*================================================================*
//* STEP020: DOWNLOAD DOT FILE TO USS FOR GRAPHVIZ RENDERING       *
//*================================================================*
//STEP020  EXEC PGM=IKJEFT01,COND=(0,NE,STEP010)
//SYSTSPRT DD SYSOUT=*
//DOTFILE  DD DSN=&&DOTFILE,DISP=(OLD,DELETE)
//JSONOUT  DD DSN=&&JSONOUT,DISP=(OLD,DELETE)
//DOTUSS   DD PATH='/u/zmfadmin/output/dependency-graph.dot',
//         PATHOPTS=(OWRONLY,OCREAT,OTRUNC),
//         PATHMODE=(SIRUSR,SIWUSR,SIRGRP),
//         FILEDATA=TEXT,
//         DCB=(RECFM=FB,LRECL=200)
//JSONUSS  DD PATH='/u/zmfadmin/output/components.json',
//         PATHOPTS=(OWRONLY,OCREAT,OTRUNC),
//         PATHMODE=(SIRUSR,SIWUSR,SIRGRP),
//         FILEDATA=TEXT,
//         DCB=(RECFM=FB,LRECL=200)
//SYSTSIN  DD *
  OCOPY INDD(DOTFILE) OUTDD(DOTUSS) TEXT
  OCOPY INDD(JSONOUT) OUTDD(JSONUSS) TEXT
/*
//*
//*================================================================*
//* STEP030: INVOKE GRAPHVIZ ON USS TO RENDER PNG/SVG              *
//* (REQUIRES GRAPHVIZ INSTALLED IN USS - apt-get/yum ON ZLINUX   *
//*  OR GRAPHVIZ FOR ZOS PORT)                                     *
//*================================================================*
//STEP030  EXEC PGM=BPXBATCH,COND=(0,NE,STEP020)
//STDOUT   DD SYSOUT=*
//STDERR   DD SYSOUT=*
//STDPARM  DD *
SH cd /u/zmfadmin/output && \
   dot -Tsvg dependency-graph.dot -o dependency-graph.svg && \
   dot -Tpng dependency-graph.dot -o dependency-graph.png && \
   echo "GRAPHVIZ RENDER COMPLETE" && \
   ls -la dependency-graph.*
/*
//
