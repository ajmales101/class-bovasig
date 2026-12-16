--------------------------------------------------------
--  DDL for Package FW_CONTRACTS_PKG
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE "BOVASIG"."FW_CONTRACTS_PKG" is

function FW_NEWContracts_Bank(pidproces in number) return varchar2;
function FW_NEWContracts_Customer(pidproces in number) return varchar2;
function FW_Contracts_MKtoMK(pidproces in number) return varchar2;
function FW_NEWContracts_Utilised(pidproces in number) return varchar2;
function FW_Collat(pidproces in number) return varchar2;
end FW_CONTRACTS_PKG;

/
