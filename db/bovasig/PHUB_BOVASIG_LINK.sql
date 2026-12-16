--------------------------------------------------------
--  DDL for DB Link PHUB_BOVASIG_LINK
--------------------------------------------------------

  CREATE DATABASE LINK "PHUB_BOVASIG_LINK"
   CONNECT TO "BOVASIG_DBLINK" IDENTIFIED BY VALUES ':1'
   USING 'phub1d';
