#!/bin/sh
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"


#Log pentru clasa care verifica si ruleaza la EOD
LOGFILENAME="/u01/app/bovasig_home/CLASE/cronlog.log"
#LOGFILESIZE=$(stat -c%s "$LOGFILENAME")

#Daca clasa nu ruleaza deja
if [ $(ps -ef | grep -v grep | grep EOD_PROCESS_HANDLER | wc -l) -lt 1 ]
then
		#exit 0 #sa nu faca nimic
		 cd /u01/app/bovasig_home/CLASE/ && "$SCRIPT_DIR/javarun2.sh" EOD_PROCESS_HANDLER  > $LOGFILENAME #scrie cu override
	    #./javarun.sh UTILS.FileTransfer 4 >> $LOGFILENAME
		
		#Copiere fisier de log
		LOGFILESIZE=$(stat -c%s "$LOGFILENAME")
		if [ $LOGFILESIZE -gt 0 ]
		then
		
			newName="/u01/file_exchange/bovasig/EOD_Cron_Logs/cron_"
			DATE=`date "+%Y%m%d"`
			DATE_WITH_TIME=`date "+%Y%m%d-%H%M%S"`
			newName+=$DATE_WITH_TIME
			newName+=".log"
			
			cp $LOGFILENAME $newName
			
		fi
		
		
		
else
		#echo "#############" >> $LOGFILENAME
		#echo "Class is already running" >> $LOGFILENAME
		#echo `date +"%T.%3N"` >> $LOGFILENAME
		#echo "#############" >> $LOGFILENAME
		exit 0
fi

