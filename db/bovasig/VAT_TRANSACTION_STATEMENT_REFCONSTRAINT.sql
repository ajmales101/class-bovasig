--------------------------------------------------------
--  Ref Constraints for Table VAT_TRANSACTION_STATEMENT
--------------------------------------------------------

  ALTER TABLE "BOVASIG"."VAT_TRANSACTION_STATEMENT" ADD CONSTRAINT "VAT_TRN_STMT_FK21" FOREIGN KEY ("ID_STMT")
	  REFERENCES "BOVASIG"."VAT_STATEMENTS" ("STMT_ID") ENABLE;
