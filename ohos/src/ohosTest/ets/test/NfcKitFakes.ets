/*
 * Copyright (C) 2026 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0 (the "License");
 *
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

import { tag } from '@kit.ConnectivityKit';

/**
 * In-memory stand-ins for ohos tag technology objects. The plugin only
 * duck-types these objects (isConnected/connect/…), so fakes let the private
 * perform* helpers run to completion without a physical NFC tag.
 */
export class FakeTagSession {
  public connected: boolean;
  public connectCount: number = 0;
  public shouldThrow: boolean = false;

  constructor(connected: boolean) {
    this.connected = connected;
  }

  isConnected(): boolean {
    if (this.shouldThrow) {
      throw new Error('remote object dead');
    }
    return this.connected;
  }

  connect(): void {
    this.connectCount += 1;
    if (this.shouldThrow) {
      throw new Error('remote object dead');
    }
    this.connected = true;
  }
}

function rejectingPromise(message: string): Promise<void> {
  return Promise.reject(new Error(message));
}

export class FakeNdefTag extends FakeTagSession {
  public writable: boolean = true;
  /** 'resolve' | 'reject:<substring injected into the error message>' */
  public writeBehavior: string = 'resolve';
  public readOnlyBehavior: string = 'resolve';
  public readBehavior: string = 'resolve';
  public readRecords: ESObject[] = [];
  public forumType: tag.NfcForumType = tag.NfcForumType.NFC_FORUM_TYPE_2;
  public canReadOnly: boolean = true;
  public maxSize: number = 504;
  public lastWritePayload: ESObject = null;

  isNdefWritable(): boolean {
    return this.writable;
  }

  getNdefTagType(): tag.NfcForumType {
    return this.forumType;
  }

  canSetReadOnly(): boolean {
    return this.canReadOnly;
  }

  getMaxTransmitSize(): number {
    return this.maxSize;
  }

  writeNdef(message: ESObject): Promise<void> {
    this.lastWritePayload = message;
    if (this.writeBehavior === 'resolve') {
      return Promise.resolve();
    }
    return rejectingPromise(this.behaviorMessage(this.writeBehavior));
  }

  setReadOnly(): Promise<void> {
    if (this.readOnlyBehavior === 'resolve') {
      return Promise.resolve();
    }
    return rejectingPromise(this.behaviorMessage(this.readOnlyBehavior));
  }

  readNdef(): Promise<ESObject> {
    if (this.readBehavior === 'resolve') {
      return Promise.resolve(new FakeNdefMessage(this.readRecords));
    }
    return Promise.reject(new Error(this.behaviorMessage(this.readBehavior)));
  }

  private behaviorMessage(behavior: string): string {
    const separator: number = behavior.indexOf(':');
    if (separator >= 0) {
      return behavior.substring(separator + 1);
    }
    return behavior;
  }
}

export class FakeNdefMessage {
  private records: ESObject[];

  constructor(records: ESObject[]) {
    this.records = records;
  }

  getNdefRecords(): ESObject[] {
    return this.records;
  }
}

export class FakeNdefRecord {
  public id: number[];
  public payload: number[];
  public rtdType: number[];
  public tnf: tag.TnfType;

  constructor(tnf: tag.TnfType, rtdType: number[], id: number[], payload: number[]) {
    this.tnf = tnf;
    this.rtdType = rtdType;
    this.id = id;
    this.payload = payload;
  }
}

export class FakeMifareClassicTag extends FakeTagSession {
  public sectorCount: number = 4;
  public blocksPerSector: number = 4;
  public tagSize: number = 4096;
  public emulated: boolean = false;
  public classicType: tag.MifareClassicType = tag.MifareClassicType.TYPE_CLASSIC;
  /** 'resolve' | 'reject:<message>' — used by authenticateSector */
  public authBehavior: string = 'resolve';
  public writeBehavior: string = 'resolve';
  /** block index -> 'reject:<message>'; blocks missing from the map resolve */
  public readFailures: Map<number, string> = new Map<number, string>();
  public authCalls: number = 0;
  public readCalls: number = 0;
  public writeCalls: number = 0;
  public lastWriteData: number[] = [];

  getType(): tag.MifareClassicType {
    return this.classicType;
  }

  getTagSize(): number {
    return this.tagSize;
  }

  getSectorCount(): number {
    return this.sectorCount;
  }

  getBlockCountInSector(sectorIndex: number): number {
    return this.blocksPerSector;
  }

  isEmulatedTag(): boolean {
    return this.emulated;
  }

  authenticateSector(sectorIndex: number, key: number[], isKeyA: boolean): Promise<void> {
    this.authCalls += 1;
    if (this.authBehavior === 'resolve') {
      return Promise.resolve();
    }
    const separator: number = this.authBehavior.indexOf(':');
    return Promise.reject(new Error(separator >= 0 ? this.authBehavior.substring(separator + 1) : this.authBehavior));
  }

  readSingleBlock(blockIndex: number): Promise<number[]> {
    this.readCalls += 1;
    const failure: string | undefined = this.readFailures.get(blockIndex);
    if (failure !== undefined) {
      return Promise.reject(new Error(failure));
    }
    const data: number[] = [];
    for (let i = 0; i < 16; i++) {
      data.push((blockIndex + i) % 256);
    }
    return Promise.resolve(data);
  }

  writeSingleBlock(blockIndex: number, data: number[]): Promise<void> {
    this.writeCalls += 1;
    this.lastWriteData = data;
    if (this.writeBehavior === 'resolve') {
      return Promise.resolve();
    }
    const separator: number = this.writeBehavior.indexOf(':');
    return Promise.reject(new Error(separator >= 0 ? this.writeBehavior.substring(separator + 1) : this.writeBehavior));
  }
}

export class FakeMifareUltralightTag extends FakeTagSession {
  public ultralightType: tag.MifareUltralightType = tag.MifareUltralightType.TYPE_ULTRALIGHT;
  public readBehavior: string = 'resolve';
  public writeBehavior: string = 'resolve';

  getType(): tag.MifareUltralightType {
    return this.ultralightType;
  }

  readMultiplePages(pageIndex: number): Promise<number[]> {
    if (this.readBehavior === 'resolve') {
      return Promise.resolve([1, 2, 3, 4, 5, 6, 7, 8]);
    }
    const separator: number = this.readBehavior.indexOf(':');
    return Promise.reject(new Error(separator >= 0 ? this.readBehavior.substring(separator + 1) : this.readBehavior));
  }

  writeSinglePage(pageIndex: number, data: number[]): Promise<void> {
    if (this.writeBehavior === 'resolve') {
      return Promise.resolve();
    }
    const separator: number = this.writeBehavior.indexOf(':');
    return Promise.reject(new Error(separator >= 0 ? this.writeBehavior.substring(separator + 1) : this.writeBehavior));
  }
}
