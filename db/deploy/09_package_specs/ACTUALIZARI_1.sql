--------------------------------------------------------
--  DDL for Package ACTUALIZARI
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE "BOVASIG"."ACTUALIZARI" is

TYPE v_arrc IS table of varchar2(25) INDEX BY BINARY_INTEGER;
TYPE v_arr IS table of number(18,2) INDEX BY BINARY_INTEGER;
TYPE v_arrdate IS table of date INDEX BY BINARY_INTEGER;

TYPE ref_cursor IS REF CURSOR;

function eroare(pcoderoare in varchar2,plang in varchar2) return varchar2;



function areverificare(pprogram in varchar2, puser in varchar2, pcodverificare out varchar2) return varchar2;

function inverificare_cl(pprogram in varchar2, pidclient in varchar2) return varchar2;

function update_parametru--_m
(
 pcodverificare   in out varchar2,
 pnumarverificare in out varchar2,
 pid              in out varchar2,
 pparpk           in varchar2,
 pnume            in varchar2,
 pvaloare1ro      in varchar2,
 pvaloare1en      in varchar2,
 pvaloare2ro      in varchar2,
 pvaloare2en      in varchar2,
 pvaloare3ro      in varchar2,
 pvaloare3en      in varchar2,
 pcmd             in varchar2,
 pprogram         in varchar2,
 puser            in varchar2,
 plang            in varchar2
) return varchar2;

function update_parametru_g
(
 pparpk           in varchar2,
 pnume            in varchar2,
 pid              in out varchar2,
 pvaloare1ro      in varchar2,
 pvaloare1en      in varchar2,
 pvaloare2ro      in varchar2,
 pvaloare2en      in varchar2,
 pvaloare3ro      in varchar2,
 pvaloare3en      in varchar2,
 pcmd             in varchar2,
 puserm           in varchar2,
 pdatam           in date,
 puserv           in varchar2,
 plang            in varchar2
)
return varchar2;

function muta_parametru(pparpk in varchar2, pdatabancara in date, perprecedenta in date) return varchar2;


--De adaugat verificari (De ex cont adhoc)
function add_manual_process--_m
(
 pid in out number,
 ptype in number,
 pbankdate in varchar2,--este pdate, data bancara pentru care se ruleaza procesul
 puser in varchar2,
 preason in varchar2,
 plang in varchar2,
 pbranch in varchar2,-- s-a scos de la corona , si forward nu foloseste
 pruntype in varchar2,
 pcontadhoc in varchar2,
 pcmd in varchar2-- new , stop,stergere,rerun
)
return varchar2;


function update_account_class
(
 pid              in out varchar2,
 paccount_class           in  varchar2,
 pdesc            in  varchar2,
 pcmd             in varchar2,
 puser            in varchar2,
 plang            in varchar2
)
return varchar2;

function update_account_class_trn_lim
(
 pid              in out varchar2,
 pstatus      in out varchar2,
 pend_date      in out varchar2,
 paccount_class           in  varchar2,
 ptrno_lim in varchar2,
 pstmt_freq in varchar2,--astea doua pot sa fie nul
 pday_in_month in varchar2,
 pdesc            in  varchar2,
 pstart_date      in varchar2,
 pcreatde      in varchar2,
 pcreatla      in varchar2,
 pcmd             in varchar2,
 pprogram         in varchar2,
 puser            in varchar2,
 plang            in varchar2
)
return varchar2;

function update_tmpl_det
(
 pid              in out varchar2,
 ptrn_code      in  varchar2,
 ptmpl_desc      in  varchar2,
 pcmd             in varchar2,
 puser            in varchar2,
 plang            in varchar2
)
return varchar2;

function update_account_class_exception
(paccountclass           in varchar2,
 pdescription          in varchar2,
 paccountclasstype           in varchar2,
 pcmd                 in varchar2,
 puser                in varchar2,
 plang                in varchar2
)
return varchar2;

end actualizari;

/
