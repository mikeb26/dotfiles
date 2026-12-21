# AWS inventory shortcuts. The prompt's account display is in 30-prompt.bash.

alias ebssnaps="aws ec2 describe-snapshots --owner-ids self --query 'Snapshots[*].{SnapId:SnapshotId,VolId:VolumeId,State:State,Progress:Progress,Name:Tags[?Key==\`Name\`].Value|[0]}' --output table"
alias amis="aws ec2 describe-images --owners self --query 'Images[*].{Name:Name, ImageId:ImageId, State:State, SnapshotId:BlockDeviceMappings[0].Ebs.SnapshotId, Public:Public}'"
alias lambdas='aws lambda list-functions --query "Functions[*].{Name:FunctionName, Mem:MemorySize, Type:PackageType, Timeout:Timeout}" --output table'

# pruneAmis: offer to deregister each of your AMIs and delete its snapshot
function pruneAmis()
{
    amis
    aws ec2 describe-images --owners self --query 'Images[*].{Name:Name, ImageId:ImageId, SnapshotId:BlockDeviceMappings[0].Ebs.SnapshotId}' --output text | while read imgId name snapId
    do
        read -r -p "Delete $name? (Y/N) [N]: " shouldDelete < /dev/tty
        if [[ "$shouldDelete" =~ ^[Yy]$ ]]
        then
            aws ec2 deregister-image --image-id $imgId
            aws ec2 delete-snapshot --snapshot-id $snapId
        fi
    done
}

function regions()
{
    for reg in $(aws ec2 describe-regions --query 'Regions[*].{RegionName,OptInStatus}' --output table | cut -f2 -d\| | grep -v Describe | fgrep -v -- ----)
    do
        echo $reg
    done
}

function missingregions()
{
    aws ec2 describe-regions --all-regions --query "Regions[*].{Name:RegionName,OptInStatus:OptInStatus}" --output table | grep -F -- 'not-opted-in' | cut -f2 -d\|
}
