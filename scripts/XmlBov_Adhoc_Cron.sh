#!/bin/sh
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"


if [ $(ps -ef | grep -v grep | grep XmlBOV | wc -l) -lt 1 ]
then
	    cd /u01/app/bovasig_home/CLASE/ && "$SCRIPT_DIR/javarun2.sh" STATEMENTS.XmlBOV GSIT adhoc
fi

if [ $(ps -ef | grep -v grep | grep FEE_REPORTS | wc -l) -lt 1 ]
then
	   cd /u01/app/bovasig_home/CLASE/ && "$SCRIPT_DIR/javarun2.sh" CSVREPORTS.FEE_REPORTS GSIT adhoc
fi

if [ $(ps -ef | grep -v grep | grep LoanStatements | wc -l) -lt 1 ]
then
	   cd /u01/app/bovasig_home/CLASE/ && "$SCRIPT_DIR/javarun2.sh" STATEMENTS.LoanStatements GSIT adhoc
fi
