# ------------------------------------------------------------------------------------------------
# Deployment history: request events and their logs, and deployment user events
#   /deployment/api/requests/{requestId}/events[/{eventId}/logs]
#   /deployment/api/deployments/{deploymentId}/userEvents
# ------------------------------------------------------------------------------------------------

class VCFARequestEvent : VCFAObject {

    [string]$RequestId
    [string]$Details
    [string]$ResourceName
    [string]$ResourceType
    [Nullable[datetime]]$Timestamp
    [bool]$HasLogs
    [bool]$UserEvent

    VCFARequestEvent([psobject]$Data, [VCFAConnection]$Connection, [string]$RequestId) : base($Data, $Connection) {
        $this.RequestId = $RequestId
    }

    hidden [void] Populate([psobject]$Data) {
        $this.Details = $Data.details
        $this.ResourceName = $Data.resourceName
        $this.ResourceType = $Data.resourceType
        $this.Timestamp = [VCFAObject]::ToDate($Data.timestamp)
        $this.HasLogs = [bool]$Data.hasLogs
        $this.UserEvent = [bool]$Data.userEvent
    }

    # --- The log is read in slices: each call returns the rows after sinceRow, until a row says eof
    [VCFARequestLogEntry[]] GetLogs() {
        $Lines = [System.Collections.Generic.List[VCFARequestLogEntry]]::new()
        $Path = "/deployment/api/requests/$($this.RequestId)/events/$($this.Id)/logs"
        $SinceRow = 0
        for ($Slice = 0; $Slice -lt 10000; $Slice++) {
            $Response = $this.Connection.Request('GET', $Path, @{ sinceRow = $SinceRow }, $null)
            $Rows = @($Response.content | Where-Object { $null -ne $_ })
            foreach ($Row in $Rows) { $Lines.Add([VCFARequestLogEntry]::new($Row, $this)) }
            if ($Rows.Count -eq 0 -or ($Rows | Where-Object { $_.eof }) -or $Response.last -ne $false) { break }
            $Next = [int]$Rows[-1].rownum + 1
            if ($Next -le $SinceRow) { break }
            $SinceRow = $Next
        }
        return $Lines.ToArray()
    }

    [string] ToString() { return "$($this.Name) $($this.ResourceName)".Trim() }
}

class VCFARequestLogEntry {

    [Nullable[datetime]]$Timestamp
    [string]$Message
    [string]$EventName
    [string]$ResourceName
    [int]$Row

    VCFARequestLogEntry([psobject]$Data, [VCFARequestEvent]$SourceEvent) {
        $this.Timestamp = [VCFAObject]::ToDate($Data.timestamp)
        $this.Message = $Data.message
        $this.Row = [int]$Data.rownum
        $this.EventName = $SourceEvent.Name
        $this.ResourceName = $SourceEvent.ResourceName
    }

    [string] ToString() { return $this.Message }
}

# --- One entry of a deployment's history: a request (create, day-2 action, delete) and its outcome
class VCFADeploymentUserEvent : VCFAObject {

    [string]$DeploymentId
    [string]$RequestId
    [string]$RequestedBy
    [string[]]$ResourceIds
    [string]$Status
    [string]$Details
    [hashtable]$Inputs
    [hashtable]$Outputs
    [Nullable[datetime]]$CreatedAt
    [Nullable[datetime]]$UpdatedAt

    VCFADeploymentUserEvent([psobject]$Data, [VCFAConnection]$Connection, [string]$DeploymentId) : base($Data, $Connection) {
        $this.DeploymentId = $DeploymentId
    }

    hidden [void] Populate([psobject]$Data) {
        $this.RequestId = $Data.requestId
        $this.RequestedBy = $Data.requestedBy
        $this.ResourceIds = @($Data.resourceIds)
        $this.Status = $Data.status
        $this.Details = $Data.details
        $this.Inputs = [VCFAObject]::ToHashtable($Data.inputs)
        $this.Outputs = [VCFAObject]::ToHashtable($Data.outputs)
        $this.CreatedAt = [VCFAObject]::ToDate($Data.createdAt)
        $this.UpdatedAt = [VCFAObject]::ToDate($Data.updatedAt)
    }

    [VCFADeploymentRequest] GetRequest() {
        return [VCFADeploymentRequest]::Get($this.Connection, $this.RequestId)
    }
}
