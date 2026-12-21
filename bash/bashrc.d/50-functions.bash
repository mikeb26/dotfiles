# General shell functions.

# rand N: print N random bytes as hex
function rand()
{
   nbytes=$1
   if [ "$nbytes" = "" ]
   then
       printf "Usage:\n\trand <numberOfBytes>\n" 1>&2
       return 1
   fi
   count=$(( $nbytes / 16 ))
   left=$(( $nbytes % 16 ))
   bytes=""
   for (( i=0 ; i!=$count ; i=i+1 ))
   do
     bytes="${bytes}`openssl rand 16 | hexdump | head -1 | cut -f2- -d' ' | sed 's/ //g'`"
   done
   odd=$(( $left % 2 ))
   left=$(( $left + $odd ))
   bytes="${bytes}`openssl rand $left | hexdump | head -1 | cut -f2- -d' ' | sed 's/ //g'`"
   if [ "$odd" == "1" ]
   then
     bytes="`echo $bytes | sed 's/[a-z0-9][a-z0-9]$//'`"
   fi
   echo $bytes
}

# loop CMD...: run CMD until it fails
function loop()
{
    if [ $# -eq 0 ]
    then
        printf "Usage:\n\tloop <args>\n" 1>&2
        return 1
    fi

    count=1
    while true
    do
        echo "`date`: Running iteration $count: $*" 1>&2
        "$@"
        if [ "$?" != "0" ]
        then
            echo "`date`: $* failed at iteration $count" 1>&2
            break
        else
            echo "`date`: $* passed at iteration $count" 1>&2
        fi
        count=$(( $count + 1 ))
    done
}

# tfind REGEX: list files under . that match, skipping .git and vendor
function tfind()
{
    local expr="$1"

    find . -type d \( -name .git -o -name vendor \) -prune -o -type f -exec egrep -l "$expr" {} \;
}

