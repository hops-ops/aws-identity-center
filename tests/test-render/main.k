
import models.ai.com.ops.hops.aws.v1alpha1 as awsv1alpha1
import models.io.upbound.dev.meta.v1alpha1 as metav1alpha1
import models.io.upbound.dev.meta.v2alpha1 as metav2alpha1
import models.k8s.apimachinery.pkg.apis.meta.v1 as metav1

# =============================================================================
# Test: Default values - organizationName defaults to metadata.name
# =============================================================================
_items = [
    metav1alpha1.CompositionTest{
        metadata.name: "defaults-organization-name-from-metadata"
        spec = {
            compositionPath: "apis/identitycenters/composition.yaml"
            xrdPath: "apis/identitycenters/definition.yaml"
            timeoutSeconds: 120
            validate: True
            # Inline fixture: no organizationName specified, should use metadata.name
            xr: {
                apiVersion: "aws.hops.ops.com.ai/v1alpha1"
                kind: "IdentityCenter"
                metadata.name: "my-org-sso"
                spec: {
                    managementPolicies: ["*"]
                    region: "us-east-1"
                    identityStoreId: "d-test123"
                    identityCenter.instanceArn: "arn:aws:sso:::instance/ssoins-test"
                    groups: [{name: "TestGroup"}]
                }
            }
            assertResources: [
                # Group name should use metadata.name (my-org-sso) as organization prefix
                {
                    apiVersion: "identitystore.aws.m.upbound.io/v1beta1"
                    kind: "Group"
                    metadata.name: "my-org-sso-ic-group-testgroup"
                    spec.forProvider.displayName: "TestGroup"
                }
            ]
        }
    },

    # =============================================================================
    # Test: organizationName overrides metadata.name
    # =============================================================================
    metav1alpha1.CompositionTest{
        metadata.name: "organization-name-override"
        spec = {
            compositionPath: "apis/identitycenters/composition.yaml"
            xrdPath: "apis/identitycenters/definition.yaml"
            timeoutSeconds: 120
            validate: True
            xr: {
                apiVersion: "aws.hops.ops.com.ai/v1alpha1"
                kind: "IdentityCenter"
                metadata.name: "my-org-sso"
                spec: {
                    organizationName: "custom-org"
                    managementPolicies: ["*"]
                    region: "us-east-1"
                    identityStoreId: "d-test123"
                    identityCenter.instanceArn: "arn:aws:sso:::instance/ssoins-test"
                    groups: [{name: "TestGroup"}]
                }
            }
            assertResources: [
                # Group name should use organizationName (custom-org) as prefix
                {
                    apiVersion: "identitystore.aws.m.upbound.io/v1beta1"
                    kind: "Group"
                    metadata.name: "custom-org-ic-group-testgroup"
                    spec.forProvider.displayName: "TestGroup"
                }
            ]
        }
    },

    # =============================================================================
    # Test: No users scenario - only groups and permission sets render
    # =============================================================================
    metav1alpha1.CompositionTest{
        metadata.name: "no-users-only-groups"
        spec = {
            compositionPath: "apis/identitycenters/composition.yaml"
            xrdPath: "apis/identitycenters/definition.yaml"
            timeoutSeconds: 120
            validate: True
            xr: {
                apiVersion: "aws.hops.ops.com.ai/v1alpha1"
                kind: "IdentityCenter"
                metadata.name: "no-users-test"
                spec: {
                    managementPolicies: ["*"]
                    region: "us-east-1"
                    identityStoreId: "d-123456"
                    identityCenter.instanceArn: "arn:aws:sso:::instance/ssoins-123"
                    # No users array - should still work
                    groups: [{name: "TestGroup", displayName: "Test Group"}]
                    permissionSets: [{
                        name: "ViewerAccess"
                        managedPolicies: ["arn:aws:iam::aws:policy/ReadOnlyAccess"]
                        assignToGroups: ["TestGroup"]
                        assignToAccounts: ["123456789012"]
                    }]
                }
            }
            assertResources: [
                {
                    apiVersion: "identitystore.aws.m.upbound.io/v1beta1"
                    kind: "Group"
                    metadata.name: "no-users-test-ic-group-testgroup"
                },
                {
                    apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                    kind: "PermissionSet"
                    metadata.name: "no-users-test-vieweraccess"
                },
                {
                    apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                    kind: "AccountAssignment"
                    metadata.name: "no-users-test-vieweraccess-assign-123456789012-group-testgroup"
                    spec.forProvider.principalType: "GROUP"
                }
            ]
        }
    },

    # =============================================================================
    # Test: Management policies override at resource level
    # =============================================================================
    metav1alpha1.CompositionTest{
        metadata.name: "management-policies-override"
        spec = {
            compositionPath: "apis/identitycenters/composition.yaml"
            xrdPath: "apis/identitycenters/definition.yaml"
            timeoutSeconds: 120
            validate: True
            xr: {
                apiVersion: "aws.hops.ops.com.ai/v1alpha1"
                kind: "IdentityCenter"
                metadata.name: "mgmt-policy-test"
                spec: {
                    managementPolicies: ["*"]  # Default for all resources
                    region: "us-east-1"
                    identityStoreId: "d-test"
                    identityCenter.instanceArn: "arn:aws:sso:::instance/ssoins-test"
                    groups: [
                        {name: "FullManaged"},  # Should inherit ["*"]
                        {
                            name: "Orphaned"
                            managementPolicies: ["Observe"]  # Override to orphan
                        }
                    ]
                }
            }
            assertResources: [
                # FullManaged group inherits default managementPolicies
                {
                    apiVersion: "identitystore.aws.m.upbound.io/v1beta1"
                    kind: "Group"
                    metadata.name: "mgmt-policy-test-ic-group-fullmanaged"
                    spec.managementPolicies: ["*"]
                },
                # Orphaned group uses overridden managementPolicies
                {
                    apiVersion: "identitystore.aws.m.upbound.io/v1beta1"
                    kind: "Group"
                    metadata.name: "mgmt-policy-test-ic-group-orphaned"
                    spec.managementPolicies: ["Observe"]
                }
            ]
        }
    },

    # =============================================================================
    # Test: External name annotation for importing existing resources
    # Uses inline externalName fields on each item
    # =============================================================================
    metav1alpha1.CompositionTest{
        metadata.name: "external-name-import"
        spec = {
            compositionPath: "apis/identitycenters/composition.yaml"
            xrdPath: "apis/identitycenters/definition.yaml"
            timeoutSeconds: 120
            validate: True
            xr: {
                apiVersion: "aws.hops.ops.com.ai/v1alpha1"
                kind: "IdentityCenter"
                metadata.name: "import-test"
                spec: {
                    managementPolicies: ["*"]
                    region: "us-east-1"
                    identityStoreId: "d-test"
                    identityCenter.instanceArn: "arn:aws:sso:::instance/ssoins-test"
                    groups: [{
                        name: "ExistingGroup"
                        externalName: "94815e08-1234-5678-9abc-def012345678"
                    }]
                    users: [{
                        username: "existing-user"
                        email: "existing@example.com"
                        externalName: "84815e08-abcd-1234-5678-901234567890"
                    }]
                    permissionSets: [{
                        name: "ExistingPS"
                        externalName: "arn:aws:sso:::permissionSet/ssoins-test/ps-existing,arn:aws:sso:::instance/ssoins-test"
                    }]
                }
            }
            assertResources: [
                {
                    apiVersion: "identitystore.aws.m.upbound.io/v1beta1"
                    kind: "Group"
                    metadata: {
                        name: "import-test-ic-group-existinggroup"
                        annotations: {
                            "crossplane.io/external-name": "94815e08-1234-5678-9abc-def012345678"
                        }
                    }
                },
                {
                    apiVersion: "identitystore.aws.m.upbound.io/v1beta1"
                    kind: "User"
                    metadata: {
                        name: "import-test-ic-user-existing-user"
                        annotations: {
                            "crossplane.io/external-name": "84815e08-abcd-1234-5678-901234567890"
                        }
                    }
                },
                {
                    apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                    kind: "PermissionSet"
                    metadata: {
                        name: "import-test-existingps"
                        annotations: {
                            "crossplane.io/external-name": "arn:aws:sso:::permissionSet/ssoins-test/ps-existing,arn:aws:sso:::instance/ssoins-test"
                        }
                    }
                }
            ]
        }
    },

    # =============================================================================
    # Test: Session duration defaults to PT1H
    # =============================================================================
    metav1alpha1.CompositionTest{
        metadata.name: "session-duration-default"
        spec = {
            compositionPath: "apis/identitycenters/composition.yaml"
            xrdPath: "apis/identitycenters/definition.yaml"
            timeoutSeconds: 120
            validate: True
            xr: {
                apiVersion: "aws.hops.ops.com.ai/v1alpha1"
                kind: "IdentityCenter"
                metadata.name: "session-test"
                spec: {
                    managementPolicies: ["*"]
                    region: "us-east-1"
                    identityStoreId: "d-test"
                    identityCenter.instanceArn: "arn:aws:sso:::instance/ssoins-test"
                    # No sessionDuration specified - should default to PT1H
                    permissionSets: [{name: "TestPS"}]
                }
            }
            assertResources: [
                {
                    apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                    kind: "PermissionSet"
                    metadata.name: "session-test-testps"
                    spec.forProvider.sessionDuration: "PT1H"
                }
            ]
        }
    },

    # =============================================================================
    # Test: Custom session duration override
    # =============================================================================
    metav1alpha1.CompositionTest{
        metadata.name: "session-duration-override"
        spec = {
            compositionPath: "apis/identitycenters/composition.yaml"
            xrdPath: "apis/identitycenters/definition.yaml"
            timeoutSeconds: 120
            validate: True
            xr: {
                apiVersion: "aws.hops.ops.com.ai/v1alpha1"
                kind: "IdentityCenter"
                metadata.name: "session-override"
                spec: {
                    managementPolicies: ["*"]
                    region: "us-east-1"
                    identityStoreId: "d-test"
                    identityCenter: {
                        instanceArn: "arn:aws:sso:::instance/ssoins-test"
                        sessionDuration: "PT4H"  # Override to 4 hours
                    }
                    permissionSets: [{name: "LongSession"}]
                }
            }
            assertResources: [
                {
                    apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                    kind: "PermissionSet"
                    metadata.name: "session-override-longsession"
                    spec.forProvider.sessionDuration: "PT4H"
                }
            ]
        }
    },

    # =============================================================================
    # Test: Default AWS tags merged onto permission sets
    # =============================================================================
    metav1alpha1.CompositionTest{
        metadata.name: "default-tags-merged"
        spec = {
            compositionPath: "apis/identitycenters/composition.yaml"
            xrdPath: "apis/identitycenters/definition.yaml"
            timeoutSeconds: 120
            validate: True
            xr: {
                apiVersion: "aws.hops.ops.com.ai/v1alpha1"
                kind: "IdentityCenter"
                metadata.name: "tags-test"
                spec: {
                    managementPolicies: ["*"]
                    region: "us-east-1"
                    identityStoreId: "d-test"
                    identityCenter: {
                        instanceArn: "arn:aws:sso:::instance/ssoins-test"
                        tags: {environment: "production"}
                    }
                    permissionSets: [{name: "TaggedPS"}]
                }
            }
            assertResources: [
                {
                    apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                    kind: "PermissionSet"
                    metadata.name: "tags-test-taggedps"
                    spec.forProvider.tags: {
                        "hops.ops.com.ai/managed": "true"
                        "hops.ops.com.ai/identitycenter": "tags-test"
                        environment: "production"
                    }
                }
            ]
        }
    },

    # =============================================================================
    # Test: Inline policy renders PermissionSetInlinePolicy resource
    # =============================================================================
    metav1alpha1.CompositionTest{
        metadata.name: "inline-policy-renders"
        spec = {
            compositionPath: "apis/identitycenters/composition.yaml"
            xrdPath: "apis/identitycenters/definition.yaml"
            timeoutSeconds: 120
            validate: True
            xr: {
                apiVersion: "aws.hops.ops.com.ai/v1alpha1"
                kind: "IdentityCenter"
                metadata.name: "inline-test"
                spec: {
                    managementPolicies: ["*"]
                    region: "us-east-1"
                    identityStoreId: "d-test"
                    identityCenter.instanceArn: "arn:aws:sso:::instance/ssoins-test"
                    permissionSets: [{
                        name: "WithInline"
                        inlinePolicy: '{"Version": "2012-10-17", "Statement": []}'
                    }]
                }
            }
            # The inline policy reaches the provider exactly as given (no added newline)
            assertResources: [
                {
                    apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                    kind: "PermissionSet"
                    metadata.name: "inline-test-withinline"
                },
                {
                    apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                    kind: "PermissionSetInlinePolicy"
                    metadata.name: "inline-test-withinline-inline"
                    spec.forProvider: {
                        permissionSetArnRef.name: "inline-test-withinline"
                        inlinePolicy: '{"Version": "2012-10-17", "Statement": []}'
                    }
                }
            ]
        }
    },

    # =============================================================================
    # Test: Customer managed policy attachment
    # =============================================================================
    metav1alpha1.CompositionTest{
        metadata.name: "customer-managed-policy"
        spec = {
            compositionPath: "apis/identitycenters/composition.yaml"
            xrdPath: "apis/identitycenters/definition.yaml"
            timeoutSeconds: 120
            validate: True
            xr: {
                apiVersion: "aws.hops.ops.com.ai/v1alpha1"
                kind: "IdentityCenter"
                metadata.name: "customer-policy-test"
                spec: {
                    managementPolicies: ["*"]
                    region: "us-east-1"
                    identityStoreId: "d-test"
                    identityCenter.instanceArn: "arn:aws:sso:::instance/ssoins-test"
                    permissionSets: [{
                        name: "WithCustomPolicy"
                        customerManagedPolicies: [{name: "MyPolicy", path: "/custom/"}]
                    }]
                }
            }
            assertResources: [
                {
                    apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                    kind: "CustomerManagedPolicyAttachment"
                    metadata.name: "customer-policy-test-withcustompolicy-customer-mypolicy"
                    spec.forProvider.customerManagedPolicyReference: {
                        name: "MyPolicy"
                        path: "/custom/"
                    }
                }
            ]
        }
    },

    # =============================================================================
    # Test: User with group membership renders GroupMembership resource
    # =============================================================================
    metav1alpha1.CompositionTest{
        metadata.name: "user-group-membership"
        spec = {
            compositionPath: "apis/identitycenters/composition.yaml"
            xrdPath: "apis/identitycenters/definition.yaml"
            timeoutSeconds: 120
            validate: True
            xr: {
                apiVersion: "aws.hops.ops.com.ai/v1alpha1"
                kind: "IdentityCenter"
                metadata.name: "membership-test"
                spec: {
                    managementPolicies: ["*"]
                    region: "us-east-1"
                    identityStoreId: "d-test"
                    identityCenter.instanceArn: "arn:aws:sso:::instance/ssoins-test"
                    groups: [{name: "Developers"}]
                    users: [{
                        username: "dev-user"
                        email: "dev@example.com"
                        groups: ["Developers"]
                    }]
                }
            }
            assertResources: [
                {
                    apiVersion: "identitystore.aws.m.upbound.io/v1beta1"
                    kind: "User"
                    metadata.name: "membership-test-ic-user-dev-user"
                },
                {
                    apiVersion: "identitystore.aws.m.upbound.io/v1beta1"
                    kind: "Group"
                    metadata.name: "membership-test-ic-group-developers"
                },
                {
                    apiVersion: "identitystore.aws.m.upbound.io/v1beta1"
                    kind: "GroupMembership"
                    metadata.name: "membership-test-ic-membership-dev-user-developers"
                    spec.forProvider: {
                        memberIdRef.name: "membership-test-ic-user-dev-user"
                        groupIdRef.name: "membership-test-ic-group-developers"
                    }
                }
            ]
        }
    },

    # =============================================================================
    # Test: Explicit assignment with principal.id (direct ID reference)
    # =============================================================================
    metav1alpha1.CompositionTest{
        metadata.name: "explicit-assignment-principal-id"
        spec = {
            compositionPath: "apis/identitycenters/composition.yaml"
            xrdPath: "apis/identitycenters/definition.yaml"
            timeoutSeconds: 120
            validate: True
            xr: {
                apiVersion: "aws.hops.ops.com.ai/v1alpha1"
                kind: "IdentityCenter"
                metadata.name: "explicit-id-test"
                spec: {
                    managementPolicies: ["*"]
                    region: "us-east-1"
                    identityStoreId: "d-test"
                    identityCenter.instanceArn: "arn:aws:sso:::instance/ssoins-test"
                    permissionSets: [{
                        name: "DirectAssign"
                        assignments: [{
                            accountId: "111111111111"
                            principal: {
                                type: "GROUP"
                                id: "existing-group-id-12345"
                            }
                        }]
                    }]
                }
            }
            assertResources: [
                {
                    apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                    kind: "AccountAssignment"
                    metadata.name: "explicit-id-test-directassign-assign-111111111111-group-existing-group-id-12345"
                    spec.forProvider: {
                        principalType: "GROUP"
                        principalId: "existing-group-id-12345"
                        targetId: "111111111111"
                    }
                }
            ]
        }
    },

    # =============================================================================
    # Test: Observed resources flow into template state
    # Note: Status is patched onto XR, verified via make validate:all --include-full-xr
    # This test verifies observed resources are available for gated rendering
    # =============================================================================
    metav1alpha1.CompositionTest{
        metadata.name: "observed-resources-available"
        spec = {
            compositionPath: "apis/identitycenters/composition.yaml"
            xrdPath: "apis/identitycenters/definition.yaml"
            timeoutSeconds: 120
            validate: True
            xr: {
                apiVersion: "aws.hops.ops.com.ai/v1alpha1"
                kind: "IdentityCenter"
                metadata.name: "observed-test"
                spec: {
                    managementPolicies: ["*"]
                    region: "us-east-1"
                    identityStoreId: "d-observed123"
                    identityCenter.instanceArn: "arn:aws:sso:::instance/ssoins-observed"
                    groups: [{name: "ObservedGroup"}]
                    permissionSets: [{
                        name: "ObservedPS"
                        managedPolicies: ["arn:aws:iam::aws:policy/ReadOnlyAccess"]
                    }]
                }
            }
            # Simulate permission set observed and ready - Usage resources gate on this
            observedResources: [
                {
                    apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                    kind: "PermissionSet"
                    metadata: {
                        name: "observed-test-observedps"
                        annotations: {"crossplane.io/composition-resource-name": "permission-set-ObservedPS"}
                    }
                    status: {
                        conditions: [{type: "Ready", status: "True"}, {type: "Synced", status: "True"}]
                        atProvider: {arn: "arn:aws:sso:::permissionSet/ssoins-observed/ps-123"}
                    }
                },
                {
                    apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                    kind: "ManagedPolicyAttachment"
                    metadata: {
                        name: "observed-test-observedps-managed-readonlyaccess"
                        annotations: {"crossplane.io/composition-resource-name": "permission-set-managed-policy-ObservedPS-readonlyaccess"}
                    }
                    status: {
                        conditions: [{type: "Ready", status: "True"}, {type: "Synced", status: "True"}]
                        atProvider: {}
                    }
                }
            ]
            # When PermissionSet and ManagedPolicyAttachment are Ready, Usage is created
            assertResources: [
                {
                    apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                    kind: "PermissionSet"
                    metadata.name: "observed-test-observedps"
                },
                {
                    apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                    kind: "ManagedPolicyAttachment"
                    metadata.name: "observed-test-observedps-managed-readonlyaccess"
                },
                # Usage resource only renders when both PS and ManagedPolicy are Ready
                {
                    apiVersion: "protection.crossplane.io/v1beta1"
                    kind: "Usage"
                    metadata.name: "delete-observed-test-observedps-managed-readonlyaccess-before-observed-test-observedps"
                    spec: {
                        replayDeletion: True
                        of: {
                            apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                            kind: "PermissionSet"
                            resourceRef.name: "observed-test-observedps"
                        }
                        by: {
                            apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                            kind: "ManagedPolicyAttachment"
                            resourceRef.name: "observed-test-observedps-managed-readonlyaccess"
                        }
                    }
                }
            ]
        }
    },

    # =============================================================================
    # Test: User display name computation (firstName + lastName)
    # =============================================================================
    metav1alpha1.CompositionTest{
        metadata.name: "user-display-name-from-names"
        spec = {
            compositionPath: "apis/identitycenters/composition.yaml"
            xrdPath: "apis/identitycenters/definition.yaml"
            timeoutSeconds: 120
            validate: True
            xr: {
                apiVersion: "aws.hops.ops.com.ai/v1alpha1"
                kind: "IdentityCenter"
                metadata.name: "display-test"
                spec: {
                    managementPolicies: ["*"]
                    region: "us-east-1"
                    identityStoreId: "d-test"
                    identityCenter.instanceArn: "arn:aws:sso:::instance/ssoins-test"
                    users: [{
                        username: "john.doe"
                        email: "john@example.com"
                        firstName: "John"
                        lastName: "Doe"
                        # No displayName - should compute from firstName + lastName
                    }]
                }
            }
            assertResources: [
                {
                    apiVersion: "identitystore.aws.m.upbound.io/v1beta1"
                    kind: "User"
                    metadata.name: "display-test-ic-user-john-doe"
                    spec.forProvider: {
                        displayName: "John Doe"
                        name: {
                            givenName: "John"
                            familyName: "Doe"
                        }
                    }
                }
            ]
        }
    },

    # =============================================================================
    # Test: User explicit displayName overrides computed
    # =============================================================================
    metav1alpha1.CompositionTest{
        metadata.name: "user-explicit-display-name"
        spec = {
            compositionPath: "apis/identitycenters/composition.yaml"
            xrdPath: "apis/identitycenters/definition.yaml"
            timeoutSeconds: 120
            validate: True
            xr: {
                apiVersion: "aws.hops.ops.com.ai/v1alpha1"
                kind: "IdentityCenter"
                metadata.name: "explicit-display-test"
                spec: {
                    managementPolicies: ["*"]
                    region: "us-east-1"
                    identityStoreId: "d-test"
                    identityCenter.instanceArn: "arn:aws:sso:::instance/ssoins-test"
                    users: [{
                        username: "jdoe"
                        email: "john@example.com"
                        firstName: "John"
                        lastName: "Doe"
                        displayName: "Johnny D"  # Explicit override
                    }]
                }
            }
            assertResources: [
                {
                    apiVersion: "identitystore.aws.m.upbound.io/v1beta1"
                    kind: "User"
                    metadata.name: "explicit-display-test-ic-user-jdoe"
                    spec.forProvider.displayName: "Johnny D"
                }
            ]
        }
    },

    # =============================================================================
    # Test: providerConfigRef defaults to organizationName
    # =============================================================================
    metav1alpha1.CompositionTest{
        metadata.name: "provider-config-defaults"
        spec = {
            compositionPath: "apis/identitycenters/composition.yaml"
            xrdPath: "apis/identitycenters/definition.yaml"
            timeoutSeconds: 120
            validate: True
            xr: {
                apiVersion: "aws.hops.ops.com.ai/v1alpha1"
                kind: "IdentityCenter"
                metadata.name: "provider-default-test"
                spec: {
                    organizationName: "my-custom-org"
                    managementPolicies: ["*"]
                    region: "us-east-1"
                    identityStoreId: "d-test"
                    identityCenter.instanceArn: "arn:aws:sso:::instance/ssoins-test"
                    # No providerConfigRef - should default to organizationName
                    groups: [{name: "TestGroup"}]
                }
            }
            assertResources: [
                {
                    apiVersion: "identitystore.aws.m.upbound.io/v1beta1"
                    kind: "Group"
                    metadata.name: "my-custom-org-ic-group-testgroup"
                    spec.providerConfigRef: {
                        name: "my-custom-org"
                        kind: "ProviderConfig"
                    }
                }
            ]
        }
    },

    # =============================================================================
    # Import: a permission set stated exactly as it is in AWS
    # =============================================================================
    # forProvider.tags is the complete tag set: no Name tag, no hops.ops.com.ai tags,
    # no spec.tags. description "" means AWS has no description. A permission set
    # that asks for neither keeps today's defaults.
    # Keys in parentheses are JMESPath expressions (they can assert a field is absent).
    metav1alpha1.CompositionTest{
        metadata.name: "import-permission-set-exact-tags-no-description"
        spec = {
            compositionPath: "apis/identitycenters/composition.yaml"
            xrdPath: "apis/identitycenters/definition.yaml"
            timeoutSeconds: 120
            validate: True
            xr: {
                apiVersion: "aws.hops.ops.com.ai/v1alpha1"
                kind: "IdentityCenter"
                metadata.name: "import-ps"
                spec: {
                    managementPolicies: ["Observe"]
                    region: "us-east-1"
                    identityStoreId: "d-test"
                    identityCenter.instanceArn: "arn:aws:sso:::instance/ssoins-test"
                    tags: {team: "platform"}
                    permissionSets: [
                        {
                            name: "Exact"
                            description: ""
                            externalName: "arn:aws:sso:::permissionSet/ssoins-test/ps-1,arn:aws:sso:::instance/ssoins-test"
                            forProvider: {tags: {CostCenter: "1234"}}
                        },
                        {
                            name: "Untagged"
                            description: ""
                            forProvider: {tags: {}}
                        },
                        {name: "Default"}
                    ]
                }
            }
            assertResources: [
                {
                    apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                    kind: "PermissionSet"
                    metadata.name: "import-ps-exact"
                    metadata.annotations: {
                        "crossplane.io/external-name": "arn:aws:sso:::permissionSet/ssoins-test/ps-1,arn:aws:sso:::instance/ssoins-test"
                    }
                    spec.managementPolicies: ["Observe"]
                    spec.forProvider: {
                        name: "Exact"
                        tags: {CostCenter: "1234"}
                        "(length(keys(tags)))": 1
                        "(contains(keys(@), 'description'))": False
                    }
                },
                {
                    apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                    kind: "PermissionSet"
                    metadata.name: "import-ps-untagged"
                    spec.forProvider: {
                        name: "Untagged"
                        "(length(keys(tags)))": 0
                        "(contains(keys(@), 'description'))": False
                    }
                },
                {
                    apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                    kind: "PermissionSet"
                    metadata.name: "import-ps-default"
                    spec.forProvider: {
                        name: "Default"
                        description: "Default permission set for import-ps"
                        tags: {
                            Name: "import-ps-default"
                            "hops.ops.com.ai/managed": "true"
                            "hops.ops.com.ai/identitycenter": "import-ps"
                            team: "platform"
                        }
                        "(length(keys(tags)))": 4
                    }
                }
            ]
        }
    },

    # =============================================================================
    # Import: users stated exactly as they are in AWS
    # =============================================================================
    # displayName "" / firstName "" mean AWS has none; email is optional;
    # forProvider.emails replaces the whole emails object (no type, no primary).
    # A user that asks for none of this keeps today's defaults.
    metav1alpha1.CompositionTest{
        metadata.name: "import-user-without-defaults"
        spec = {
            compositionPath: "apis/identitycenters/composition.yaml"
            xrdPath: "apis/identitycenters/definition.yaml"
            timeoutSeconds: 120
            validate: True
            xr: {
                apiVersion: "aws.hops.ops.com.ai/v1alpha1"
                kind: "IdentityCenter"
                metadata.name: "import-user"
                spec: {
                    managementPolicies: ["Observe"]
                    region: "us-east-1"
                    identityStoreId: "d-test"
                    identityCenter.instanceArn: "arn:aws:sso:::instance/ssoins-test"
                    users: [
                        {username: "svc-deploy", displayName: "", firstName: ""},
                        {
                            username: "jane"
                            displayName: "Jane"
                            firstName: ""
                            email: "jane@example.com"
                            forProvider: {emails: {value: "jane@example.com"}}
                        },
                        {username: "legacy", email: "legacy@example.com"}
                    ]
                }
            }
            assertResources: [
                {
                    apiVersion: "identitystore.aws.m.upbound.io/v1beta1"
                    kind: "User"
                    metadata.name: "import-user-ic-user-svc-deploy"
                    spec.forProvider: {
                        userName: "svc-deploy"
                        "(contains(keys(@), 'displayName'))": False
                        "(contains(keys(@), 'name'))": False
                        "(contains(keys(@), 'emails'))": False
                    }
                },
                {
                    apiVersion: "identitystore.aws.m.upbound.io/v1beta1"
                    kind: "User"
                    metadata.name: "import-user-ic-user-jane"
                    spec.forProvider: {
                        userName: "jane"
                        displayName: "Jane"
                        emails: {value: "jane@example.com"}
                        "(length(keys(emails)))": 1
                        "(contains(keys(@), 'name'))": False
                    }
                },
                {
                    apiVersion: "identitystore.aws.m.upbound.io/v1beta1"
                    kind: "User"
                    metadata.name: "import-user-ic-user-legacy"
                    spec.forProvider: {
                        userName: "legacy"
                        displayName: "legacy"
                        name: {givenName: "legacy"}
                        emails: {value: "legacy@example.com", type: "work", primary: True}
                    }
                }
            ]
        }
    },

    # =============================================================================
    # Strings that look like YAML syntax or other types stay the strings given
    # =============================================================================
    metav1alpha1.CompositionTest{
        metadata.name: "strings-with-yaml-syntax-stay-strings"
        spec = {
            compositionPath: "apis/identitycenters/composition.yaml"
            xrdPath: "apis/identitycenters/definition.yaml"
            timeoutSeconds: 120
            validate: True
            xr: {
                apiVersion: "aws.hops.ops.com.ai/v1alpha1"
                kind: "IdentityCenter"
                metadata.name: "strings"
                spec: {
                    managementPolicies: ["*"]
                    region: "us-east-1"
                    providerConfigRef.name: "123456789012"
                    identityStoreId: "d-test"
                    identityCenter: {
                        instanceArn: "arn:aws:sso:::instance/ssoins-test"
                        relayState: "https://example.com/?a=b#c"
                    }
                    groups: [
                        {name: "Ops: On-Call"},
                        {name: "on", displayName: "On", description: "Yes"}
                    ]
                    users: [{
                        username: "null"
                        displayName: "Doe, Jane: SRE #1"
                        firstName: "True"
                        lastName: "123"
                        email: "jane@example.com"
                        groups: ["Ops: On-Call"]
                    }]
                    permissionSets: [{
                        name: "123"
                        description: "Break-glass: prod & staging <admins>"
                        customerManagedPolicies: [{name: "on", path: "/1/"}]
                        assignToGroups: ["Ops: On-Call"]
                        assignToAccounts: ["012345678901"]
                    }]
                }
            }
            assertResources: [
                {
                    apiVersion: "identitystore.aws.m.upbound.io/v1beta1"
                    kind: "Group"
                    metadata.name: "strings-ic-group-ops--on-call"
                    metadata.annotations: {
                        "crossplane.io/composition-resource-name": "identity-center-group-Ops: On-Call"
                    }
                    spec.forProvider.displayName: "Ops: On-Call"
                    spec.providerConfigRef.name: "123456789012"
                },
                {
                    apiVersion: "identitystore.aws.m.upbound.io/v1beta1"
                    kind: "Group"
                    metadata.name: "strings-ic-group-on"
                    spec.forProvider: {displayName: "On", description: "Yes"}
                },
                {
                    apiVersion: "identitystore.aws.m.upbound.io/v1beta1"
                    kind: "User"
                    metadata.name: "strings-ic-user-null"
                    spec.forProvider: {
                        userName: "null"
                        displayName: "Doe, Jane: SRE #1"
                        name: {givenName: "True", familyName: "123"}
                    }
                },
                {
                    apiVersion: "identitystore.aws.m.upbound.io/v1beta1"
                    kind: "GroupMembership"
                    metadata.name: "strings-ic-membership-null-ops--on-call"
                },
                {
                    apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                    kind: "PermissionSet"
                    metadata.name: "strings-123"
                    spec.forProvider: {
                        name: "123"
                        description: "Break-glass: prod & staging <admins>"
                        relayState: "https://example.com/?a=b#c"
                    }
                },
                {
                    apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                    kind: "CustomerManagedPolicyAttachment"
                    metadata.name: "strings-123-customer-on"
                    spec.forProvider.customerManagedPolicyReference: {name: "on", path: "/1/"}
                },
                {
                    apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                    kind: "AccountAssignment"
                    metadata.name: "strings-123-assign-012345678901-group-opson-call"
                    spec.forProvider: {
                        principalType: "GROUP"
                        targetId: "012345678901"
                        principalIdFromGroupRef.name: "strings-ic-group-ops--on-call"
                    }
                }
            ]
        }
    },

    # =============================================================================
    # Permissions boundary: AWS managed policy or customer managed policy reference
    # =============================================================================
    metav1alpha1.CompositionTest{
        metadata.name: "permissions-boundary"
        spec = {
            compositionPath: "apis/identitycenters/composition.yaml"
            xrdPath: "apis/identitycenters/definition.yaml"
            timeoutSeconds: 120
            validate: True
            xr: {
                apiVersion: "aws.hops.ops.com.ai/v1alpha1"
                kind: "IdentityCenter"
                metadata.name: "boundary"
                spec: {
                    managementPolicies: ["*"]
                    region: "us-east-1"
                    identityStoreId: "d-test"
                    identityCenter.instanceArn: "arn:aws:sso:::instance/ssoins-test"
                    permissionSets: [
                        {
                            name: "Managed"
                            managementPolicies: ["Observe"]
                            permissionsBoundary.managedPolicyArn: "arn:aws:iam::aws:policy/PowerUserAccess"
                        },
                        {
                            name: "Customer"
                            permissionsBoundary.customerManagedPolicyReference: {name: "TeamBoundary"}
                        }
                    ]
                }
            }
            observedResources: [
                {
                    apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                    kind: "PermissionSet"
                    metadata: {
                        name: "boundary-managed"
                        annotations: {"crossplane.io/composition-resource-name": "permission-set-Managed"}
                    }
                    status: {
                        conditions: [{type: "Ready", status: "True"}, {type: "Synced", status: "True"}]
                        atProvider: {arn: "arn:aws:sso:::permissionSet/ssoins-test/ps-1"}
                    }
                },
                {
                    apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                    kind: "PermissionsBoundaryAttachment"
                    metadata: {
                        name: "boundary-managed-boundary"
                        annotations: {"crossplane.io/composition-resource-name": "permission-set-permissions-boundary-Managed"}
                    }
                    status: {
                        conditions: [{type: "Ready", status: "True"}, {type: "Synced", status: "True"}]
                        atProvider: {}
                    }
                }
            ]
            assertResources: [
                {
                    apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                    kind: "PermissionsBoundaryAttachment"
                    metadata.name: "boundary-managed-boundary"
                    spec.managementPolicies: ["Observe"]
                    spec.forProvider: {
                        instanceArn: "arn:aws:sso:::instance/ssoins-test"
                        permissionSetArnRef.name: "boundary-managed"
                        permissionsBoundary: {managedPolicyArn: "arn:aws:iam::aws:policy/PowerUserAccess"}
                        "(length(keys(permissionsBoundary)))": 1
                    }
                },
                # Both the permission set and its boundary are Ready: deletion order is protected
                {
                    apiVersion: "protection.crossplane.io/v1beta1"
                    kind: "Usage"
                    metadata.name: "delete-boundary-managed-boundary-before-boundary-managed"
                    spec: {
                        of: {kind: "PermissionSet", resourceRef.name: "boundary-managed"}
                        by: {kind: "PermissionsBoundaryAttachment", resourceRef.name: "boundary-managed-boundary"}
                    }
                },
                {
                    apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                    kind: "PermissionsBoundaryAttachment"
                    metadata.name: "boundary-customer-boundary"
                    spec.forProvider: {
                        permissionSetArnRef.name: "boundary-customer"
                        permissionsBoundary.customerManagedPolicyReference: {name: "TeamBoundary", path: "/"}
                        "(length(keys(permissionsBoundary)))": 1
                    }
                }
            ]
        }
    },

    # =============================================================================
    # Two names that produce the same resource name: distinct key + forProvider name
    # =============================================================================
    # "a.b" and "a_b" both become ...-ic-user-a-b; "Admin.Access" and "Admin_Access"
    # both become ...-admin-access. The second of each pair uses a different key and
    # states its real AWS name in forProvider.
    metav1alpha1.CompositionTest{
        metadata.name: "colliding-names-use-key-and-forprovider-name"
        spec = {
            compositionPath: "apis/identitycenters/composition.yaml"
            xrdPath: "apis/identitycenters/definition.yaml"
            timeoutSeconds: 120
            validate: True
            xr: {
                apiVersion: "aws.hops.ops.com.ai/v1alpha1"
                kind: "IdentityCenter"
                metadata.name: "keys"
                spec: {
                    managementPolicies: ["Observe"]
                    region: "us-east-1"
                    identityStoreId: "d-test"
                    identityCenter.instanceArn: "arn:aws:sso:::instance/ssoins-test"
                    users: [
                        {username: "a.b"},
                        {username: "a-b-2", forProvider: {userName: "a_b"}}
                    ]
                    permissionSets: [
                        {name: "Admin.Access"},
                        {
                            name: "Admin-Access-2"
                            forProvider: {name: "Admin_Access"}
                            assignments: [{accountId: "111111111111", principal: {type: "USER", id: "user-id-2", name: "a-b-2"}}]
                        }
                    ]
                }
            }
            assertResources: [
                {
                    apiVersion: "identitystore.aws.m.upbound.io/v1beta1"
                    kind: "User"
                    metadata.name: "keys-ic-user-a-b"
                    spec.forProvider.userName: "a.b"
                },
                {
                    apiVersion: "identitystore.aws.m.upbound.io/v1beta1"
                    kind: "User"
                    metadata.name: "keys-ic-user-a-b-2"
                    spec.forProvider.userName: "a_b"
                },
                {
                    apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                    kind: "PermissionSet"
                    metadata.name: "keys-admin-access"
                    spec.forProvider.name: "Admin.Access"
                },
                {
                    apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                    kind: "PermissionSet"
                    metadata.name: "keys-admin-access-2"
                    spec.forProvider.name: "Admin_Access"
                },
                {
                    apiVersion: "ssoadmin.aws.m.upbound.io/v1beta1"
                    kind: "AccountAssignment"
                    metadata.name: "keys-admin-access-2-assign-111111111111-user-a-b-2"
                    spec.forProvider: {
                        permissionSetArnRef.name: "keys-admin-access-2"
                        principalType: "USER"
                        principalId: "user-id-2"
                    }
                }
            ]
        }
    }
]

items = _items
