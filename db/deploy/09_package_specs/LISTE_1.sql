--------------------------------------------------------
--  DDL for Package LISTE
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE "BOVASIG"."LISTE" is

TYPE v_arrc IS table of varchar2(25) INDEX BY BINARY_INTEGER;
TYPE v_arr IS table of number(18,2) INDEX BY BINARY_INTEGER;
TYPE v_arrdate IS table of date INDEX BY BINARY_INTEGER;

TYPE ref_cursor IS REF CURSOR;

function eroare(pcoderoare in varchar2,plang in varchar2) return varchar2;

FUNCTION lista_parametrii(sircautare in varchar2,cod in varchar2,pdata in varchar2, plang in varchar2,ppagina varchar2) return ref_cursor;

FUNCTION lista_upload_accounts_m(
                        pdata in varchar2,
                        ppag in varchar2, plang in varchar2)
RETURN ref_cursor;

FUNCTION lista_updateAccounts(pidfisier in varchar2)
RETURN ref_cursor;

function bv_clob_to_table
(
 pidfisier in number,puser in varchar2
)
return varchar2;

FUNCTION lista_statements(pidstatements      in varchar2,     paccount       in varchar2,
                          pdela        in varchar2,     ppanala in varchar2,
                          ppagina  in varchar2,          plang  in varchar2)
RETURN ref_cursor;

FUNCTION lista_statements_charges(pidstatements in varchar2, paccount in varchar2, pdela in varchar2, ppanala in varchar2,
  ppagina in varchar2, plang in varchar2)
  RETURN ref_cursor;

  FUNCTION lista_corona_param_load_header(pdata in varchar2,ppag in varchar2, plang in varchar2)
  RETURN ref_cursor;
  FUNCTION lista_corona_param_files(pidfisier in varchar2)
RETURN ref_cursor;
FUNCTION corona_param_clob_to_table(pidcoronaloadheader in number) return varchar2;

FUNCTION lista_procese_corona(pdata in varchar2,ppag in varchar2, plang in varchar2,pprtype in number)
RETURN ref_cursor;
FUNCTION lista_procese_fw(pdata in varchar2,ppag in varchar2, plang in varchar2)
RETURN ref_cursor;

FUNCTION lista_account_class(sircautare in varchar2,
cod in varchar2,pdata in varchar2, plang in varchar2,ppagina varchar2)
RETURN ref_cursor;

FUNCTION lista_acc_class_trn_lim(pdata in varchar2,paccount_class in varchar2,ppag in varchar2, plang in varchar2)
RETURN ref_cursor;

FUNCTION lista_templates(pid in varchar2,pdesc in varchar2,ppag in varchar2, plang in varchar2)
RETURN ref_cursor;

FUNCTION lista_tmpl_det(pdata in varchar2,ptrn_code in varchar2,ptmpl_desc in varchar2,ppag in varchar2, plang in varchar2)
RETURN ref_cursor;

FUNCTION lista_procese_fee(pdata in varchar2,ppag in varchar2, plang in varchar2)
RETURN ref_cursor;

FUNCTION lista_fee_statements(pidstatements      in varchar2,     paccount       in varchar2,
                          pdela        in varchar2,     ppanala in varchar2,
                          ppagina  in varchar2,          plang  in varchar2)
RETURN ref_cursor;
 FUNCTION lista_procese_utility(pdata in varchar2,ppag in varchar2, plang in varchar2,pprtype in number)
RETURN ref_cursor;

FUNCTION lista_procese_auditrep(pdata in varchar2,ppag in varchar2, plang in varchar2,pprtype in number)
RETURN ref_cursor;
FUNCTION lista_fis_utx(pdata in varchar2,ppag in varchar2)
RETURN ref_cursor;
FUNCTION lista_det_utx(pidfisier in varchar2)
RETURN ref_cursor;
function detalii_to_clean_table_utx
(
  pidfis in number
)
return varchar2;

function lista_account_class_r(paccountclass in varchar2,pdescription in varchar2,paccountclasstype in varchar2)
RETURN ref_cursor;

FUNCTION charge_exception_list( paccountclass in varchar2, pdescription in varchar2,
                                paccountclasstype in varchar2, ppagina in varchar2)
                        
RETURN ref_cursor;
end liste;

/
