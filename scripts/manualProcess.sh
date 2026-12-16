#!/bin/sh
#Manually run a report generation process
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

#Ruleaza clasa pt procesul respectiv, ajunge aici daca a inserat cu succes in baza de date
#
HOME=$HOME
PROCESS_TYPE=$1 #tipul procesului
PROCESS_ID=$2 #idul procesului
ENV=$3 #GSIT SAU TEST

#TODO DE SCRIS INTR-UN LOG Poate(Oricum clasa java poate sa citeasca tot outputul procesului)
echo "ID PROCESS:$PROCESS_ID"
echo "TIP PROCESS:$PROCESS_TYPE"

#Verificare daca clasa ruleaza? Nu are cum, a fost inserat in baza de date, adica nu exista initiat,in procesare
#cand incepe clasa modifica statusul


case $PROCESS_TYPE in #SWITCH
	"4")
		#Daca dau erori din java, Inainte de scris log se pot citii system outurile
		"$SCRIPT_DIR/javarun2.sh" CSVREPORTS.CORONA_FILES $ENV $PROCESS_ID
		#./javarun.sh UTILS.FileTransfer $PROCESS_TYPE
		;;
	"5")
		"$SCRIPT_DIR/javarun2.sh" CSVREPORTS.COR91_FORWARD_BANK $ENV $PROCESS_ID
		;;
	"6")
		"$SCRIPT_DIR/javarun2.sh" CSVREPORTS.COR90_FORWARD_CUST $ENV $PROCESS_ID
		;;
	"7")
		"$SCRIPT_DIR/javarun2.sh" CSVREPORTS.COR92_FORWARD_MARKET_TO_MARKET $ENV $PROCESS_ID
		;;
	"8")
		"$SCRIPT_DIR/javarun2.sh" CSVREPORTS.COR89_FORWARD_NEWUTILIZED $ENV $PROCESS_ID
		;;
	"9")
		"$SCRIPT_DIR/javarun2.sh" CSVREPORTS.COR93_FORWARD_COLLATERAL $ENV $PROCESS_ID
		;;
	"10")
		"$SCRIPT_DIR/javarun2.sh" CSVREPORTS.FEE_REPORTS $ENV "batch" $PROCESS_ID
		;;
	"11")
		"$SCRIPT_DIR/javarun2.sh" CSVREPORTS.COR83_UTILITY_PAYMENTS $ENV $PROCESS_ID
		;;
	"12")
		"$SCRIPT_DIR/javarun2.sh" CSVREPORTS.COR31_AUDIT_SI_ACTIVITY $ENV $PROCESS_ID
		;;
	*)
		;;
esac




