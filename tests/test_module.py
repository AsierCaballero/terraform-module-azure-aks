"""
Tests del módulo Terraform: validan la configuración sin necesidad de Azure.
Ejecutar: python -m unittest tests/test_module.py -v

Comprueba:
  - Que las variables.tf tienen defaults sensatos
  - Que los outputs.tf existen y son los esperados
  - Que los ejemplos tienen la estructura correcta
  - Validaciones de los valores de variables
"""
import os
import re
import sys
import unittest


# Directorio raíz del módulo
MODULE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def _read(filename):
    path = os.path.join(MODULE_DIR, filename)
    if not os.path.exists(path):
        raise FileNotFoundError(f"No existe: {path}")
    with open(path) as f:
        return f.read()


class TestModuleStructure(unittest.TestCase):
    """Verifica que el módulo tiene todos los archivos requeridos."""

    REQUIRED_FILES = [
        "main.tf",
        "variables.tf",
        "outputs.tf",
        "versions.tf",
        "README.md",
        "examples/basic/main.tf",
        "examples/production/main.tf",
    ]

    def test_required_files_exist(self):
        for filename in self.REQUIRED_FILES:
            path = os.path.join(MODULE_DIR, filename)
            self.assertTrue(
                os.path.exists(path),
                f"Archivo requerido no encontrado: {filename}"
            )

    def test_no_hardcoded_subscription_ids(self):
        """Los IDs de subscripción no deben estar hardcodeados."""
        for tf_file in ["main.tf", "variables.tf", "outputs.tf"]:
            content = _read(tf_file)
            # Patrón UUID que podría ser un subscription ID
            uuids = re.findall(
                r'(?<!["\'])([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})(?!["\'])',
                content
            )
            self.assertEqual(
                len(uuids), 0,
                f"{tf_file} contiene posibles IDs hardcodeados: {uuids}"
            )


class TestVariables(unittest.TestCase):
    """Verifica que las variables tienen el contenido correcto."""

    def setUp(self):
        self.content = _read("variables.tf")

    def _get_variable_blocks(self):
        """Extrae los bloques variable {} del archivo."""
        return re.findall(r'variable\s+"(\w+)"\s+\{([^}]+(?:\{[^}]*\}[^}]*)*)\}',
                          self.content, re.DOTALL)

    def test_required_variables_exist(self):
        required = [
            "cluster_name", "location", "resource_group_name",
            "environment", "vnet_subnet_id"
        ]
        for var in required:
            self.assertIn(
                f'variable "{var}"', self.content,
                f"Variable requerida no encontrada: {var}"
            )

    def test_all_variables_have_description(self):
        blocks = self._get_variable_blocks()
        for name, body in blocks:
            self.assertIn(
                "description", body,
                f'Variable "{name}" no tiene description'
            )

    def test_environment_validation_exists(self):
        """La variable environment debe tener validación de valores."""
        self.assertIn("validation", self.content)
        self.assertIn('"dev"', self.content)
        self.assertIn('"staging"', self.content)
        self.assertIn('"prod"', self.content)

    def test_sku_tier_validation_exists(self):
        self.assertIn('"Free"', self.content)
        self.assertIn('"Standard"', self.content)

    def test_sensible_defaults(self):
        """Verificar que algunos defaults críticos son los correctos."""
        # SKU tier default debe ser Standard (producción)
        self.assertIsNotNone(
            re.search(r'variable.*?"sku_tier".*?default.*?=.*?"Standard"',
                      self.content, re.DOTALL),
            'sku_tier default should be Standard'
        )

    def test_tags_variable_exists(self):
        self.assertIn('variable "tags"', self.content)
        self.assertIn('map(string)', self.content)


class TestOutputs(unittest.TestCase):
    """Verifica que los outputs esenciales existen."""

    def setUp(self):
        self.content = _read("outputs.tf")

    def _get_output_names(self):
        return re.findall(r'output\s+"(\w+)"', self.content)

    def test_required_outputs_exist(self):
        required = [
            "cluster_id",
            "cluster_name",
            "kube_config",
            "cluster_identity_principal_id",
            "kubelet_identity_object_id",
            "oidc_issuer_url",
            "node_resource_group",
        ]
        outputs = self._get_output_names()
        for output in required:
            self.assertIn(output, outputs, f"Output requerido no encontrado: {output}")

    def test_sensitive_outputs_marked(self):
        """Los outputs con credenciales deben ser sensitive = true."""
        sensitive_outputs = ["kube_config", "kube_config_client_key",
                             "kube_config_client_certificate"]
        for output in sensitive_outputs:
            # Buscar el bloque del output
            pattern = rf'output\s+"{output}".*?sensitive\s*=\s*true'
            match = re.search(pattern, self.content, re.DOTALL)
            self.assertIsNotNone(
                match,
                f'Output "{output}" debería tener sensitive = true'
            )

    def test_all_outputs_have_description(self):
        blocks = re.findall(r'output\s+"(\w+)"\s+\{([^}]+)\}', self.content, re.DOTALL)
        for name, body in blocks:
            self.assertIn(
                "description", body,
                f'Output "{name}" no tiene description'
            )


class TestMainTf(unittest.TestCase):
    """Verifica la lógica del main.tf."""

    def setUp(self):
        self.content = _read("main.tf")

    def test_lifecycle_ignores_node_count(self):
        """El autoscaler cambia node_count — Terraform no debe revertirlo."""
        self.assertIn("ignore_changes", self.content)
        self.assertIn("node_count", self.content)

    def test_lifecycle_ignores_kubernetes_version(self):
        """Los upgrades manuales no deben ser revertidos por Terraform."""
        self.assertIn("kubernetes_version", self.content)

    def test_uses_for_each_for_node_pools(self):
        """Los node pools adicionales deben usar for_each, no count."""
        self.assertIn("for_each = var.additional_node_pools", self.content)

    def test_diagnostic_settings_exist(self):
        """Los logs de diagnóstico deben estar configurados."""
        self.assertIn("azurerm_monitor_diagnostic_setting", self.content)
        self.assertIn("kube-audit", self.content)

    def test_acr_pull_role_assignment(self):
        """El kubelet debe tener permisos AcrPull."""
        self.assertIn("AcrPull", self.content)
        self.assertIn("kubelet_identity", self.content)

    def test_required_version_constraint(self):
        content = _read("versions.tf")
        self.assertIn("required_version", content)
        self.assertIn(">= 1.5.0", content)


class TestExamples(unittest.TestCase):
    """Verifica que los ejemplos son coherentes."""

    def test_basic_example_uses_free_tier(self):
        content = _read("examples/basic/main.tf")
        self.assertIn('"Free"', content)

    def test_production_example_uses_standard_tier(self):
        content = _read("examples/production/main.tf")
        self.assertIn('"Standard"', content)

    def test_production_has_private_cluster(self):
        content = _read("examples/production/main.tf")
        self.assertIn("private_cluster_enabled", content)
        self.assertIn("true", content)

    def test_production_has_multiple_node_pools(self):
        content = _read("examples/production/main.tf")
        self.assertIn("additional_node_pools", content)
        # Al menos 2 node pools
        count = content.count('vm_size')
        self.assertGreater(count, 1, "El ejemplo de producción debe tener múltiples node pools")

    def test_production_has_maintenance_window(self):
        content = _read("examples/production/main.tf")
        self.assertIn("maintenance_window_day", content)

    def test_production_has_tags(self):
        content = _read("examples/production/main.tf")
        self.assertIn("tags", content)
        self.assertIn("managed_by", content)


if __name__ == "__main__":
    unittest.main(verbosity=2)
