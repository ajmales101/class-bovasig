#!/bin/sh

FILENAME="/u01/app/bovasig_home/CLASE/newuser.txt"
java -classpath "/u01/app/bovasig_home/CLASE/ojdbc6.jar":"/u01/app/bovasig_home/CLASE/." UTILS/BOV_USER_MANAGER $1 $2 $3 $4 > $FILENAME