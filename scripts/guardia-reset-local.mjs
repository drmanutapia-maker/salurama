#!/usr/bin/env node
// Guardia que se corre antes de "supabase db reset" para impedir que el
// comando toque por accidente la base de datos de produccion.
//
// Dos barreras, cualquiera de las dos basta para abortar:
//   1) supabase status debe reportar un DB_URL local (127.0.0.1 o localhost).
//   2) supabase/.temp/project-ref no debe coincidir con la variable de
//      entorno SALURAMA_PROD_REF (el ID de produccion no se guarda en el
//      repo; si la variable no esta definida, el guardia aborta).
//
// Modo de prueba: con --solo-verificar, el guardia corre las comprobaciones
// y termina sin ejecutar "supabase db reset".
//
// Gancho solo de pruebas: las variables de entorno SALURAMA_GUARD_TEST_DB_URL
// y SALURAMA_GUARD_TEST_PROJECT_REF_FILE, que solo se usan si
// SALURAMA_GUARD_TEST=1, permiten simular un DB_URL o un project-ref falsos
// sin tocar nada real. En uso normal (sin SALURAMA_GUARD_TEST=1) estas
// variables se ignoran por completo.

import { execSync } from "node:child_process";
import { readFileSync, existsSync } from "node:fs";

const soloVerificar = process.argv.includes("--solo-verificar");
const modoPrueba = process.env.SALURAMA_GUARD_TEST === "1";

function abortar(mensaje) {
  console.error("GUARDIA: " + mensaje);
  process.exit(1);
}

function obtenerDbUrl() {
  if (modoPrueba && process.env.SALURAMA_GUARD_TEST_DB_URL !== undefined) {
    return process.env.SALURAMA_GUARD_TEST_DB_URL;
  }
  let salida;
  try {
    // --output json da un formato fijo que no cambia entre versiones del
    // CLI (una version instalada en esta maquina imprime una tabla bonita
    // en su lugar, que no se puede parsear de forma confiable).
    salida = execSync("supabase status --output json", { encoding: "utf8" });
  } catch (error) {
    abortar(
      "no se pudo ejecutar 'supabase status --output json'. Verifica que el stack local este corriendo."
    );
  }
  let datos;
  try {
    datos = JSON.parse(salida);
  } catch (error) {
    abortar(
      "no se pudo interpretar la salida de 'supabase status --output json' como JSON. No se permite continuar."
    );
  }
  if (!datos.DB_URL) {
    abortar("la salida de 'supabase status --output json' no tiene la clave DB_URL.");
  }
  return datos.DB_URL;
}

function obtenerProjectRef() {
  const ruta =
    modoPrueba && process.env.SALURAMA_GUARD_TEST_PROJECT_REF_FILE !== undefined
      ? process.env.SALURAMA_GUARD_TEST_PROJECT_REF_FILE
      : "supabase/.temp/project-ref";
  if (!existsSync(ruta)) {
    return null;
  }
  return readFileSync(ruta, "utf8").trim();
}

// Barrera 1: el destino debe ser local.
const dbUrl = obtenerDbUrl();
const esLocal = dbUrl.includes("127.0.0.1") || dbUrl.includes("localhost");
if (!esLocal) {
  abortar("el DB_URL no apunta a una base local (127.0.0.1 o localhost). No se permite continuar.");
}

// Barrera 2: el project-ref vinculado no debe ser el de produccion.
const prodRef = process.env.SALURAMA_PROD_REF;
if (!prodRef) {
  abortar(
    "falta definir la variable de entorno SALURAMA_PROD_REF con el ID del proyecto de produccion. Sin ella el guardia no puede comprobar que no estas apuntando a produccion, asi que no se permite continuar."
  );
}

const projectRef = obtenerProjectRef();
if (projectRef !== null && projectRef === prodRef) {
  abortar(
    "supabase/.temp/project-ref coincide con SALURAMA_PROD_REF (el ID de produccion). No se permite continuar."
  );
}

console.log("GUARDIA: comprobaciones superadas. Destino local confirmado, no es produccion.");

if (soloVerificar) {
  console.log("GUARDIA: --solo-verificar activo, no se ejecuta el reset.");
  process.exit(0);
}

execSync("supabase db reset", { stdio: "inherit" });
