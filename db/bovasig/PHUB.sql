--------------------------------------------------------
--  DDL for DB Link PHUB
--------------------------------------------------------

  CREATE DATABASE LINK "PHUB"
   CONNECT TO "BOVASIG_DBLINK" IDENTIFIED BY VALUES ':1'
   USING 'phub1d';
