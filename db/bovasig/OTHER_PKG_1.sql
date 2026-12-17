--------------------------------------------------------
--  DDL for Package OTHER_PKG
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE "BOVASIG"."OTHER_PKG" as
TYPE ref_cursor IS REF CURSOR;

type osb_view_rec_set is table of view_full_trn_desc_v0_1%rowtype;
--oracle application context attributes
function set_trn_attr_ctx(pac_no in FCUBS.actb_daily_log.ac_no%TYPE,pdata DATE) return varchar2;
--select din view
function select_view_det_trn_ref_cur(pac_no in FCUBS.actb_daily_log.ac_no%TYPE,pdata DATE) return ref_cursor;
function select_view_det_trn(pac_no in FCUBS.actb_daily_log.ac_no%TYPE,pdata DATE) return ref_cursor;
function select_view_det_trn_as_tbl(pac_no in FCUBS.actb_daily_log.ac_no%TYPE,pdata DATE) return osb_view_rec_set pipelined;
function get_trn_det_sch(puser in VARCHAR2) RETURN varchar2;

end OTHER_PKG;

/
