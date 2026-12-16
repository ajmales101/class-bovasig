#!/bin/sh


#Log pentru clasa care verifica si ruleaza la EOD
LOGFILENAME="/u01/app/bovasig_home/CLASE/cronlog.log"


LOGFILESIZE=$(stat -c%s "$LOGFILENAME")
echo $LOGFILESIZE
if [ $LOGFILESIZE -gt 0 ]
then
	newName="/u01/file_exchange/bovasig/EOD_Cron_Logs/cron_"
	DATE=`date "+%Y%m%d"`
	DATE_WITH_TIME=`date "+%Y%m%d-%H%M%S"`
	newName+=$DATE_WITH_TIME
	newName+=".log"
	echo $LOGFILENAME
	echo $newName
	cp $LOGFILENAME $newName
fi
