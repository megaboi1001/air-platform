#!/usr/bin/env python3
import json
import os
import sys
import requests # type: ignore
import hcl2 # type: ignore

HCP_TOKEN = os.getenv('TFE_TOKEN')
ORG_NAME = "anhdd01"
TFVARS_PATH = 'terraform.tfvars'
SENSITIVE_VARS = ['db_password', 'os_master_user_password']

if not HCP_TOKEN:
    print("Error: TFE_TOKEN environment variable not set")
    sys.exit(1)

headers = {
    'Authorization': f'Bearer {HCP_TOKEN}',
    'Content-Type': 'application/vnd.api+json'
}

# List workspaces
print("\nFetching workspaces...\n")
response = requests.get(f'https://app.terraform.io/api/v2/organizations/{ORG_NAME}/workspaces', headers=headers)

if response.status_code != 200:
    print(f"Error: {response.json()}")
    sys.exit(1)

workspaces = response.json()['data']
print("Available workspaces:")
for idx, ws in enumerate(workspaces, 1):
    print(f"{idx}. {ws['attributes']['name']}")

choice = int(input("\nSelect workspace number: ")) - 1
workspace_id = workspaces[choice]['id']
WORKSPACE_NAME = workspaces[choice]['attributes']['name']

print(f"\nUsing: {WORKSPACE_NAME}\n")

# Read and upload
with open(TFVARS_PATH, 'r') as f:
    tfvars = hcl2.load(f)

# Get existing variables
existing_vars = {}
response = requests.get(f'https://app.terraform.io/api/v2/workspaces/{workspace_id}/vars', headers=headers)
if response.status_code == 200:
    for var in response.json()['data']:
        existing_vars[var['attributes']['key']] = {
            'id': var['id'],
            'value': var['attributes']['value']
        }

created = []
updated = []
failed = []

for key, value in tfvars.items():
    if isinstance(value, bool):
        hcl_value = str(value).lower()
        is_hcl = False
    elif isinstance(value, (list, dict)):
        hcl_value = json.dumps(value)
        is_hcl = True
    else:
        hcl_value = str(value)
        is_hcl = False
    
    data = {
        'data': {
            'type': 'vars',
            'attributes': {
                'key': key,
                'value': hcl_value,
                'category': 'terraform',
                'hcl': is_hcl,
                'sensitive': key in SENSITIVE_VARS
            }
        }
    }
    
    # Update if exists, create if not
    if key in existing_vars:
        data['data']['id'] = existing_vars[key]['id']
        response = requests.patch(f'https://app.terraform.io/api/v2/workspaces/{workspace_id}/vars/{existing_vars[key]["id"]}', headers=headers, json=data)
        if response.status_code in [200, 201]:
            changed = existing_vars[key]['value'] != hcl_value
            updated.append((key, 'Changed' if changed else 'No change'))
        else:
            failed.append((key, response.json()))
    else:
        data['data']['relationships'] = {
            'workspace': {'data': {'id': workspace_id, 'type': 'workspaces'}}
        }
        response = requests.post(f'https://app.terraform.io/api/v2/workspaces/{workspace_id}/vars', headers=headers, json=data)
        if response.status_code in [200, 201]:
            created.append(key)
        else:
            failed.append((key, response.json()))

# Print results
print("\n" + "="*60)
if created:
    print(f"\n✓ CREATED ({len(created)}):")
    print("-" * 60)
    for var in created:
        print(f"  • {var}")

if updated:
    print(f"\n✓ UPDATED ({len(updated)}):")
    print("-" * 60)
    for var, status in updated:
        print(f"  • {var:<40} [{status}]")

if failed:
    print(f"\n✗ FAILED ({len(failed)}):")
    print("-" * 60)
    for var, error in failed:
        print(f"  • {var}: {error}")

print("\n" + "="*60)
print(f"\nSummary: {len(created)} created, {len(updated)} updated, {len(failed)} failed")
