--------------------------------------------------------
--  DDL for Table BV_LOAN_EVENTS_MAPPING
--------------------------------------------------------

  CREATE TABLE "BOVASIG"."BV_LOAN_EVENTS_MAPPING" 
   (	"EVENT_CODE" VARCHAR2(4 BYTE), 
	"EVENT_DESC" VARCHAR2(255 BYTE), 
	"AMOUNT_TAG" VARCHAR2(35 BYTE), 
	"RULE" VARCHAR2(255 BYTE), 
	"TAKE_DRCR_LEG" VARCHAR2(2 BYTE), 
	"AMOUNT_SIGN" VARCHAR2(3 BYTE), 
	"IMPACT" VARCHAR2(255 BYTE), 
	"BALANCE_IMPACT_SIGN" VARCHAR2(1 BYTE), 
	"TRANSACTION_DESC" VARCHAR2(255 BYTE), 
	"SHOWIN_STMT_FLAG" VARCHAR2(1 BYTE), 
	"COMPONENT_DESC" VARCHAR2(100 BYTE), 
	"CONDITION" VARCHAR2(1 BYTE), 
	"SHEET_NAME" VARCHAR2(50 BYTE), 
	"CREDIT_TEAM_COMMENTS" VARCHAR2(4000 BYTE), 
	"DATE_CREATED" DATE, 
	"CREATED_BY" VARCHAR2(100 BYTE)
   ) SEGMENT CREATION IMMEDIATE 
  PCTFREE 10 PCTUSED 40 INITRANS 1 MAXTRANS 255 
 NOCOMPRESS LOGGING
  STORAGE(INITIAL 65536 NEXT 1048576 MINEXTENTS 1 MAXEXTENTS 2147483645
  PCTINCREASE 0 FREELISTS 1 FREELIST GROUPS 1
  BUFFER_POOL DEFAULT FLASH_CACHE DEFAULT CELL_FLASH_CACHE DEFAULT)
  TABLESPACE "BOVASIG" ;

   COMMENT ON COLUMN "BOVASIG"."BV_LOAN_EVENTS_MAPPING"."EVENT_DESC" IS 'descrierea din excelul de la Alex';
   COMMENT ON COLUMN "BOVASIG"."BV_LOAN_EVENTS_MAPPING"."TAKE_DRCR_LEG" IS 'poate fi DR sau CR, in functie de coloana asta se pune conditia "not null" pe drtrnrefno sau crtrnrefno';
   COMMENT ON COLUMN "BOVASIG"."BV_LOAN_EVENTS_MAPPING"."AMOUNT_SIGN" IS 'poate fi +, - sau +/- (este semnul sumei de pe coloana amount din cltb_event_entries, daca pe amount se gasesc doar valori negative-> va fi minus pe coloana asta)';
   COMMENT ON COLUMN "BOVASIG"."BV_LOAN_EVENTS_MAPPING"."IMPACT" IS 'impactul pe balanta';
   COMMENT ON COLUMN "BOVASIG"."BV_LOAN_EVENTS_MAPPING"."BALANCE_IMPACT_SIGN" IS 'poate fi + sau - sau nimic, este semnul care se pune pentru a modifica balanta';
   COMMENT ON COLUMN "BOVASIG"."BV_LOAN_EVENTS_MAPPING"."TRANSACTION_DESC" IS 'valoarea care se pune pe tag-ul transaction description';
   COMMENT ON COLUMN "BOVASIG"."BV_LOAN_EVENTS_MAPPING"."SHOWIN_STMT_FLAG" IS 'Y sau N . Y = se pune tranzactia pe extras; N = nu se pune pe extras (join pe event_code si amount_tag)';
   COMMENT ON COLUMN "BOVASIG"."BV_LOAN_EVENTS_MAPPING"."COMPONENT_DESC" IS 'se ia de aici, sau cum se lua inainte daca e null, dar fara hardcodare pe event';
   COMMENT ON COLUMN "BOVASIG"."BV_LOAN_EVENTS_MAPPING"."CONDITION" IS 'Y/N, se adauga conditia: substr(STTL_ACC,1,3)<>''16.''  .conditie in plus, pe langa drtrnrefno/crtrnrefno is not null';
   COMMENT ON COLUMN "BOVASIG"."BV_LOAN_EVENTS_MAPPING"."SHEET_NAME" IS 'numele sheet-ului din excelul de la Alex';
   COMMENT ON TABLE "BOVASIG"."BV_LOAN_EVENTS_MAPPING"  IS 'tabel ce contine event_code, amount_tag pt extrasele loan';
