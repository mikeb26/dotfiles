# Prompt: [host aws:account]:dir (git status)$
#
# The AWS account and region show when they differ from the defaults, and
# the prompt refreshes when the AWS session or region changes. A failed
# command adds ($? = N) in front.

#force_color_prompt=yes
export COLOR_PROMPT=""
export GIT_PS1_SHOWDIRTYSTATE=true
export GIT_PS1_SHOWSTASHSTATE=true
export GIT_PS1_SHOWUNTRACKEDFILES=true
export GIT_PS1_SHOWUPSTREAM=verbose
export GIT_PS1_SHOWCONFLICTSTATE=yes
export GIT_PS1_SHOWCOLORHINTS=true

# set a fancy prompt (non-color, unless we know we "want" color)
case "$TERM" in
    xterm-color) COLOR_PROMPT=yes;;
    xterm-256color) COLOR_PROMPT=yes;;
    xterm-ghostty) COLOR_PROMPT=yes;;
esac

if [ -n "$force_color_prompt" ]; then
    if [ -x /usr/bin/tput ] && tput setaf 1 >&/dev/null; then
	# We have color support; assume it's compliant with Ecma-48
	# (ISO/IEC-6429). (Lack of such support is extremely rare, and such
	# a case would tend to support setf rather than setaf.)
	COLOR_PROMPT=yes
    else
	COLOR_PROMPT=
    fi
fi
unset force_color_prompt

# terminal escape sequences
green='\[\e[0;32m\]'
brightGreen='\[\e[01;32m\]'
blue='\[\e[01;34m\]'
red='\[\e[01;31m\]'
purple='\[\e[0;35m\]'
darkRed='\[\e[0;31m\]'
pink='\[\e[01;35m\]'
resetColor='\[\e[0m\]'
blinkStart='\[\e[5m\]'
blinkEnd='\[\e[25m\]'

export promptSuffix='$'
export promptSuffixColor='$'
if [ "$UID" == "0" ]
then
    promptSuffix='#'
    promptSuffixColor="$blinkStart$pink#$resetColor$blinkEnd"
fi

export userPrefix=''
if [ "$LOGNAME" != "mbrown" ]
then
    userPrefix="\u@"
fi

# Names for AWS account numbers, from 25-aws-accounts.bash, which is not
# checked in (see README.md). Other accounts show as their number.
declare -A awsAcctNames

function getAwsAcct()
{
    local acctNum=$(aws sts get-caller-identity --cli-read-timeout 5 --query "Account" --output text 2>/dev/null)
    [ -n "$acctNum" ] && echo "${awsAcctNames[$acctNum]:-$acctNum}"
}

function __aws_ps1()
{
    local acct=$(getAwsAcct)
    if [ "$acct" != "" ]
    then
        if [ "$AWS_REGION" != "us-east-2" ]
        then
            echo " aws:$acct.$AWS_REGION"
        else
            echo " aws:$acct"
        fi
    fi
}

function reset_ps1()
{
    AWSPS1=$(__aws_ps1)
    COLORPS1_PRE="[$green$userPrefix\h$resetColor$purple$AWSPS1$resetColor]:$blue\\w$resetColor"
    COLORPS1_POST="$promptSuffixColor "
    MONOPS1="[${userPrefix}\h${AWSPS1}]:\w"

    case "$TERM" in
        xterm*|rxvt*)
            TITLEBAR="\[\e]0;${MONOPS1}\a\]"
            ;;
        *)
            TITLEBAR=""
            ;;
    esac

    export PS1_TITLE="$TITLEBAR"
    export PS1_PRE="$COLORPS1_PRE"
    export PS1_POST="$COLORPS1_POST"
    export PS1_MONO="${TITLEBAR}${MONOPS1}\$(__git_ps1)${promptSuffix} "
}

reset_ps1

export PROMPT_COMMAND=__prompt_command  # Func to gen PS1 after CMDs

export PS1AWS_SESSION=$AWS_SESSION_TOKEN
export PS1AWS_REGION=$AWS_REGION

function __prompt_command() {
    local lastCmdRet="$?"
    local lastCmdRetString='\$?'
    local ps1Prefix=''

    if [ "$PS1AWS_SESSION" != "$AWS_SESSION_TOKEN" ] || [ "$PS1AWS_REGION" != "$AWS_REGION" ]; then
        export PS1AWS_SESSION=$AWS_SESSION_TOKEN
        export PS1AWS_REGION=$AWS_REGION
        reset_ps1
    fi

    if [ "$lastCmdRet" != "0" ]; then
        if [ "$COLOR_PROMPT" != yes ]; then
            ps1Prefix="($lastCmdRetString = $lastCmdRet) "
        else
            ps1Prefix="(${darkRed}$lastCmdRetString = $lastCmdRet${resetColor}) "
        fi
    fi

    if [ "$COLOR_PROMPT" = yes ]; then
        # Two-argument __git_ps1 activates GIT_PS1_SHOWCOLORHINTS using Ghostty's ANSI colors
        __git_ps1 "${PS1_TITLE}${ps1Prefix}${PS1_PRE}" "${PS1_POST}"
    else
        PS1="${ps1Prefix}${PS1_MONO}"
    fi

    # share history between open shells
    history -a
    history -n
}

