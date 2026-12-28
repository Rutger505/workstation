import { readFileSync } from "node:fs";
import { home } from "./paths.ts";

export type Values = Record<string, string>;

const systemCa = "/etc/ssl/certs/ca-certificates.crt";
const methods: Record<string, [string, string]> = {
  "PEAP + MSCHAPv2": ["PEAP", "MSCHAPV2"],
  "TTLS + PAP": ["TTLS", "Tunneled-PAP"],
};

export const methodNames = Object.keys(methods);

export function configFile(ssid: string): string {
  const name = /^[A-Za-z0-9 _-]+$/.test(ssid) ? ssid : `=${Buffer.from(ssid).toString("hex")}`;
  return `/var/lib/iwd/${name}.8021x`;
}

function configValue(text: string): string {
  const escaped = text.replaceAll("\\", "\\\\");
  return escaped.startsWith(" ") ? `\\s${escaped.slice(1)}` : escaped;
}

function readCertificates(path: string): string {
  const data = readFileSync(path.replace(/^~(?=\/|$)/, home));
  const text = data.toString("latin1");
  if (!text.includes("-----BEGIN")) {
    return `-----BEGIN CERTIFICATE-----\n${data.toString("base64").replace(/.{1,64}/g, "$&\n")}-----END CERTIFICATE-----\n`;
  }
  // iwd accepts nothing between the blocks
  const blocks = text.match(/-----BEGIN CERTIFICATE-----[\s\S]*?-----END CERTIFICATE-----/g);
  if (!blocks) throw new Error(`no certificate in ${path}`);
  return blocks.join("\n");
}

/** An iwd network file; throws when the CA certificate can't be read */
export function enterpriseConfig(values: Values): string {
  const { identity = "", password = "", anonymous, domain, ca } = values;
  const [method, inner] = methods[values.method ?? ""]!;
  const lines = [
    "[Security]",
    `EAP-Method=${method}`,
    `EAP-Identity=${configValue(anonymous || identity)}`,
    `EAP-${method}-Phase2-Method=${inner}`,
    `EAP-${method}-Phase2-Identity=${configValue(identity)}`,
    `EAP-${method}-Phase2-Password=${configValue(password)}`,
  ];
  if (domain) lines.push(`EAP-${method}-ServerDomainMask=${configValue(domain)}`);
  if (ca) {
    // Embedded: iwd's sandbox can't read the home directory
    lines.push(`EAP-${method}-CACert=embed:ca`, "", "[@pem@ca]", readCertificates(ca));
  } else if (domain) {
    lines.push(`EAP-${method}-CACert=${systemCa}`);
  }
  return `${lines.join("\n")}\n`;
}
