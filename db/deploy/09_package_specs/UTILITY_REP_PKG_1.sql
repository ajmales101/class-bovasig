--------------------------------------------------------
--  DDL for Package UTILITY_REP_PKG
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE PACKAGE "BOVASIG"."UTILITY_REP_PKG" is

/*
modificat 21.02.2020
rula mult la eod pentru ca folosea tabelul bv_all_ac_entries
am adaugat o functie noua in pachet care foloseste stg_trn_daily_log in loc de bv_all_ac_entries
functia insert_utility_COR83 se apeleaza din interfata (pentru rularea unor date vechi)
functia insert_utility_COR83_EOD se apeleaza in is_eod (pentru rularea datei bancare curente)

modificat 09.06.2020
pentru CPRD-1944 -> procese manuale rulau greu, am modificat codul pentru insert_utility_COR_83, am inlocuit tabela bv_all_ac_entries

modificat 25.06.2020
pentru CPRD-1944 -> pe dev, am modificat un inner join in left join

modificat 17.07.2020 (pe dev)
pentru CREQ-367 si CPRD-1944 -> am modificat inner join-urile in left join
                             -> am adaugat un union all pentru modulul PC (pe stg_utility_transactions)

modificat 21.07.2022
pentru CREQ-690 -> am adaugat select pentru detalii OBPM

modificat 16.08.2022 -> pentru OBPM am inlocuit selectul din union

modificat 27.05.2024
pentru CPRD-7830 -> am adaugat selecturi pentru afisarea tranzactiilor externe ale unui client. Doru


modified 31.03.2025
For CPRD-12357 -> enabled parallel. added parallel and append in the insert for stg_utility_transactions table only for the regeneration function not eod. 

modified 03.04.2025
for CPRD-12357 -> the insert into stg_utility_transactions table was split into multiple inserts to run faster only for regeneration function, not at EOD
*/
function insert_utility_COR83(pidproces in number) return varchar2;

function insert_utility_COR83_EOD(pidproces in number)
    return varchar2;

end UTILITY_REP_PKG;


/
