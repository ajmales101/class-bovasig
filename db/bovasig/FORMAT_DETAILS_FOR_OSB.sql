--------------------------------------------------------
--  DDL for Function FORMAT_DETAILS_FOR_OSB
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE FUNCTION "BOVASIG"."FORMAT_DETAILS_FOR_OSB" (
                                         final_details1   IN VARCHAR2,
                                         final_details2   IN VARCHAR2,
                                         final_details3   IN VARCHAR2,
                                         final_details4   IN VARCHAR2,
                                         final_details5   IN VARCHAR2,
                                         final_details6   IN VARCHAR2,
                                         final_details7   IN VARCHAR2,
										 final_details8   IN VARCHAR2,
                                         narrative        IN VARCHAR2,
                                         trn_ref_no       IN VARCHAR2,
                                         ac_entry_sr_no   IN VARCHAR2,
                                         util_details1    IN VARCHAR2,
                                         util_details2    IN VARCHAR2,
                                         util_details3    IN VARCHAR2,
                                         util_details4    IN VARCHAR2,
                                         util_details5    IN VARCHAR2
                                         )
    RETURN VARCHAR2
IS
    out_narrative   VARCHAR2 (4000);

BEGIN
    out_narrative := '';


    IF LENGTH (TRIM (final_details1)) > 0
    THEN
        out_narrative := out_narrative || final_details1 || CHR (13);
    END IF;

    IF LENGTH (TRIM (final_details2)) > 0
    THEN
        out_narrative := out_narrative || final_details2 || CHR (13);
    END IF;

    IF LENGTH (TRIM (final_details3)) > 0
    THEN
        out_narrative := out_narrative || final_details3 || CHR (13);
    END IF;

    IF LENGTH (TRIM (final_details4)) > 0
    THEN
        out_narrative := out_narrative || final_details4 || CHR (13);
    END IF;

    IF LENGTH (TRIM (final_details5)) > 0
    THEN
        out_narrative := out_narrative || final_details5 || CHR (13);
    END IF;

    IF LENGTH (TRIM (final_details6)) > 0
    THEN
        out_narrative := out_narrative || final_details6 || CHR (13);
    END IF;

    IF LENGTH (TRIM (final_details7)) > 0
    THEN
        out_narrative := out_narrative || final_details7 || CHR (13);
    END IF;

    IF LENGTH (TRIM (final_details8)) > 0
    THEN
        out_narrative := out_narrative || final_details8 || CHR (13);
    END IF;

    IF LENGTH (TRIM (narrative)) > 0
    THEN
        out_narrative := out_narrative || narrative || CHR (13);
    END IF;

    out_narrative :=
        out_narrative || 'REF: ' || trn_ref_no || ' - ' || ac_entry_sr_no;

        
        
        
    RETURN out_narrative;
END;

/
